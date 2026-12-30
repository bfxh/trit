//! 稠密 GEMM：`C = A·B`，三值输入、`i32` 输出。
//!
//! 形状上是三层：
//!
//! 1. [`gemm_naive`]：标量三重循环，`i64` 累加，只用来对拍与当基线；
//! 2. [`gemm_packed`]：A 行主序、B 列主序，逐行扫列，每条点积交给
//!    [`trit_dot::dot_words`]（它自带 `popcnt` 运行时派发）；
//! 3. [`gemm_packed_threads`]：把行块切给若干线程，各行写自己的 `out` 切片。
//!
//! 为什么不是「一个点积一条 `dot_words` 就完了」：那样每次都要重新取 B 的列切片，
//! 且每条点积的固定开销（形状检查 + 指令集判定）会被放大 `m·n` 次。这里把
//! 「行切片取一次、列切片顺序扫」写死，线程只切行，输出天然无锁。

use trit_dot::dot_words;

use crate::pack::{GemmError, PackedMatrix, pack_cols, pack_rows};

/// 标量参考：`m×n×k` 三重循环，`i64` 累加后收成 `i32`。
pub fn gemm_naive(m: usize, n: usize, k: usize, a: &[i8], b: &[i8]) -> Result<Vec<i32>, GemmError> {
    expect(Some(m * k), a.len())?;
    expect(Some(k * n), b.len())?;
    let mut out = vec![0i32; m * n];
    for i in 0..m {
        for j in 0..n {
            let mut acc = 0i64;
            for l in 0..k {
                acc += i64::from(a[i * k + l]) * i64::from(b[l * n + j]);
            }
            out[i * n + j] = clamp(acc);
        }
    }
    Ok(out)
}

/// 打包后单线程乘法。
pub fn gemm_packed(a: &PackedMatrix, b: &PackedMatrix) -> Result<Vec<i32>, GemmError> {
    gemm_packed_threads(a, b, 1)
}

/// 打包后按行分块的乘法；`threads` 会被夹到 `1..=m`。
pub fn gemm_packed_threads(
    a: &PackedMatrix,
    b: &PackedMatrix,
    threads: usize,
) -> Result<Vec<i32>, GemmError> {
    if a.cols() != b.rows() {
        return Err(GemmError::Mismatch {
            k: a.cols(),
            rows: b.rows(),
        });
    }
    let (m, n) = (a.rows(), b.cols());
    let mut out = vec![0i32; m * n];
    if m == 0 || n == 0 {
        return Ok(out);
    }
    let threads = threads.max(1).min(m);
    if threads == 1 {
        for row in 0..m {
            fill_row(a, b, row, &mut out[row * n..(row + 1) * n]);
        }
        return Ok(out);
    }
    let rows_per = m.div_ceil(threads);
    std::thread::scope(|scope| {
        for (chunk, block) in out.chunks_mut(rows_per * n).enumerate() {
            let row0 = chunk * rows_per;
            scope.spawn(move || {
                for (local, row_out) in block.chunks_mut(n).enumerate() {
                    fill_row(a, b, row0 + local, row_out);
                }
            });
        }
    });
    Ok(out)
}

/// 一步到底：校验 + 打包 + 多线程乘法。
pub fn gemm(m: usize, n: usize, k: usize, a: &[i8], b: &[i8]) -> Result<Vec<i32>, GemmError> {
    expect(Some(m * k), a.len())?;
    expect(Some(k * n), b.len())?;
    let packed_a = pack_rows(m, k, a)?;
    let packed_b = pack_cols(k, n, b)?;
    gemm_packed_threads(&packed_a, &packed_b, auto_threads(m, n, k))
}

/// 线程数的默认口径（实测见 README）：
///
/// - 工作量小于 4 M MAC 时不起线程：`n=128` 上 24 线程比单线程慢 8×，
///   因为线程创建就吃掉 0.6 ms，而整趟只要 0.1 ms；
/// - 否则每 64 行一个线程，且不超过可用并行度：`n=512` 的最优是 8 线程（3.1×），
///   `n=1024` 在 24 线程见顶（6.9×），再往上被 B 的带宽压住。
#[must_use]
pub fn auto_threads(m: usize, n: usize, k: usize) -> usize {
    let work = m.saturating_mul(n).saturating_mul(k);
    if work < 4_000_000 {
        return 1;
    }
    let available = std::thread::available_parallelism().map_or(1, |value| value.get());
    available.min((m / 64).max(1)).max(1)
}

fn expect(expected: Option<usize>, got: usize) -> Result<(), GemmError> {
    match expected {
        Some(expected) if expected != got => Err(GemmError::Shape { expected, got }),
        Some(_) => Ok(()),
        None => Ok(()),
    }
}

fn fill_row(a: &PackedMatrix, b: &PackedMatrix, row: usize, out: &mut [i32]) {
    let (a_pos, a_neg) = a.row_words(row);
    for (col, slot) in out.iter_mut().enumerate() {
        let (b_pos, b_neg) = b.col_words(col);
        // SAFETY 无关：dot_words 自己校验长度并派发 popcnt；这里长度由打包不变式保证。
        let value = dot_words(a_pos, a_neg, b_pos, b_neg).unwrap_or(0);
        *slot = clamp(value);
    }
}

#[allow(clippy::cast_possible_truncation)]
fn clamp(value: i64) -> i32 {
    value.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32
}

#[cfg(test)]
mod tests {
    use super::*;

    fn xorshift(state: &mut u64) -> u64 {
        let mut x = *state;
        x ^= x << 13;
        x ^= x >> 7;
        x ^= x << 17;
        *state = x;
        x
    }

    fn trits(count: usize, seed: u64) -> Vec<i8> {
        let mut state = seed | 1;
        (0..count)
            .map(|_| match xorshift(&mut state) % 3 {
                0 => -1,
                1 => 0,
                _ => 1,
            })
            .collect()
    }

    #[test]
    fn bit_parallel_matches_naive() {
        for (m, n, k) in [(1, 1, 1), (3, 5, 7), (4, 4, 64), (5, 3, 65), (8, 9, 130)] {
            let a = trits(m * k, 0x1234_5678 ^ m as u64);
            let b = trits(k * n, 0x9abc_def0 ^ n as u64);
            let fast = gemm(m, n, k, &a, &b).expect("合法");
            let slow = gemm_naive(m, n, k, &a, &b).expect("合法");
            assert_eq!(fast, slow, "形状 {m}×{n}×{k}");
        }
    }

    #[test]
    fn k_zero_gives_zeros() {
        assert_eq!(gemm(2, 3, 0, &[], &[]).expect("合法"), vec![0; 6]);
    }

    #[test]
    fn threads_do_not_change_results() {
        let (m, n, k) = (7, 11, 70);
        let a = trits(m * k, 42);
        let b = trits(k * n, 43);
        let pa = pack_rows(m, k, &a).expect("合法");
        let pb = pack_cols(k, n, &b).expect("合法");
        let single = gemm_packed_threads(&pa, &pb, 1).expect("合法");
        for threads in [2, 3, 8] {
            assert_eq!(
                gemm_packed_threads(&pa, &pb, threads).expect("合法"),
                single
            );
        }
    }

    #[test]
    fn shape_mismatch_is_reported() {
        assert_eq!(
            gemm(2, 2, 3, &[0; 6], &[0; 4]),
            Err(GemmError::Shape {
                expected: 6,
                got: 4
            })
        );
        let pa = pack_rows(2, 3, &[0; 6]).expect("合法");
        let pb = pack_cols(2, 2, &[0; 4]).expect("合法");
        assert_eq!(
            gemm_packed(&pa, &pb),
            Err(GemmError::Mismatch { k: 3, rows: 2 })
        );
    }
}
