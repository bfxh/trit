//! 读数：三值位并行 vs `f32` 两个循环顺序，外加线程扫描。
//!
//! 为什么要带 `f32` 基线：只说「比标量三值快 70×」不够，读者会问「那跟 `f32` 比呢」。
//! 这里把同尺寸的 `f32` 稠密乘也跑一遍——一个是教科书三重循环（`i-j-l`），
//! 一个是对缓存与自动向量化友好的 `i-l-j`（累加一行）。三值那两行的加速比
//! 仍以标量三值为基线，`f32` 两行只用来回答「值不值」。
//!
//! 另附 `B/MAC`：三值 2 bit/trit，`f32` 32 bit，同一形状下每 MAC 要搬的字节差 16×；
//! 这个数比「快几倍」更能说明三值在带宽上省在哪。

use std::hint::black_box;
use std::time::{Duration, Instant};

use trit_gemm::{auto_threads, gemm_naive, gemm_packed_threads, pack_cols, pack_rows};

/// 教科书三重循环：`i-j-l`，`f32` 累加。
#[must_use]
pub fn f32_naive(m: usize, n: usize, k: usize, a: &[f32], b: &[f32]) -> Vec<f32> {
    let mut out = vec![0.0f32; m * n];
    for i in 0..m {
        for j in 0..n {
            let mut acc = 0.0f32;
            for l in 0..k {
                acc += a[i * k + l] * b[l * n + j];
            }
            out[i * n + j] = acc;
        }
    }
    out
}

/// `i-l-j`：外层取 A 的一个元素，内层扫整行 B——顺序读、利于自动向量化。
#[must_use]
pub fn f32_ikj(m: usize, n: usize, k: usize, a: &[f32], b: &[f32]) -> Vec<f32> {
    let mut out = vec![0.0f32; m * n];
    for i in 0..m {
        for l in 0..k {
            let scale = a[i * k + l];
            if scale == 0.0 {
                continue;
            }
            let row = &b[l * n..(l + 1) * n];
            let target = &mut out[i * n..(i + 1) * n];
            for (slot, value) in target.iter_mut().zip(row) {
                *slot += scale * value;
            }
        }
    }
    out
}

/// 打一张表：标量三值、位并行 1T/NT、`f32` 两种循环。
pub fn bench(n: usize) {
    let a = trits(n * n, 3);
    let b = trits(n * n, 5);
    let macs = (n as f64) * (n as f64) * (n as f64);

    let packed_a = pack_rows(n, n, &a).expect("合法");
    let packed_b = pack_cols(n, n, &b).expect("合法");
    let threads = auto_threads(n, n, n);

    let (naive_time, naive_out) = timed(|| gemm_naive(n, n, n, &a, &b).expect("合法"));
    let (single_time, single_out) =
        timed(|| gemm_packed_threads(&packed_a, &packed_b, 1).expect("合法"));
    let (multi_time, multi_out) =
        timed(|| gemm_packed_threads(&packed_a, &packed_b, threads).expect("合法"));
    if naive_out != single_out || naive_out != multi_out {
        println!("FAIL 三种实现对不上，读数不可信");
        std::process::exit(1);
    }

    let fa: Vec<f32> = a.iter().map(|value| f32::from(*value)).collect();
    let fb: Vec<f32> = b.iter().map(|value| f32::from(*value)).collect();
    let (f32_naive_time, f32_naive_out) = timed(|| f32_naive(n, n, n, &fa, &fb));
    let (f32_ikj_time, f32_ikj_out) = timed(|| f32_ikj(n, n, n, &fa, &fb));
    let expected: Vec<f32> = naive_out.iter().map(|value| *value as f32).collect();
    if f32_naive_out != expected || f32_ikj_out != expected {
        println!("FAIL f32 基线与三值结果对不上（整数范围内应当精确相等）");
        std::process::exit(1);
    }

    let trit_bytes = (n * n * 2) as f64 / 8.0 * 2.0 / macs + (n * n * 4) as f64 / macs;
    let f32_bytes = (n * n * 4) as f64 * 3.0 / macs;

    println!("n={n}  线程={threads}  乘法数={:.2} G", macs / 1e9);
    println!(
        "{:<16} {:>10} {:>10} {:>11} {:>9}",
        "实现", "耗时", "ns/MAC", "G MAC/s", "B/MAC"
    );
    print_row("三值 标量三重", naive_time, macs, trit_bytes);
    print_row("三值 位并行 1T", single_time, macs, trit_bytes);
    print_row("三值 位并行 NT", multi_time, macs, trit_bytes);
    print_row("f32 i-j-l", f32_naive_time, macs, f32_bytes);
    print_row("f32 i-l-j", f32_ikj_time, macs, f32_bytes);
    println!(
        "对三值标量：1T {:.1}×，NT {:.1}×；对 f32 i-l-j：NT {:.1}×",
        naive_time.as_secs_f64() / single_time.as_secs_f64(),
        naive_time.as_secs_f64() / multi_time.as_secs_f64(),
        f32_ikj_time.as_secs_f64() / multi_time.as_secs_f64()
    );
}

/// 线程数扫描：固定形状，打印 2..=32 线程相对 1 线程的加速比。
pub fn sweep(n: usize) {
    let a = trits(n * n, 3);
    let b = trits(n * n, 5);
    let packed_a = pack_rows(n, n, &a).expect("合法");
    let packed_b = pack_cols(n, n, &b).expect("合法");
    let (base, expected) = timed(|| gemm_packed_threads(&packed_a, &packed_b, 1).expect("合法"));
    println!("n={n}  1 线程 {:.3} ms", base.as_secs_f64() * 1e3);
    for threads in [2, 3, 4, 6, 8, 12, 16, 24, 32] {
        if threads > n {
            continue;
        }
        let (time, out) =
            timed(|| gemm_packed_threads(&packed_a, &packed_b, threads).expect("合法"));
        assert_eq!(out, expected, "线程数改变结果");
        println!(
            "threads={threads:<3} {:>8.3} ms  {:>5.1}×",
            time.as_secs_f64() * 1e3,
            base.as_secs_f64() / time.as_secs_f64()
        );
    }
}

fn print_row(label: &str, time: Duration, macs: f64, bytes_per_mac: f64) {
    let seconds = time.as_secs_f64();
    println!(
        "{label:<16} {:>7.3} ms {:>9.2} {:>11.3} {:>9.3}",
        seconds * 1e3,
        seconds * 1e9 / macs,
        macs / seconds / 1e9,
        bytes_per_mac
    );
}

fn timed<T>(mut body: impl FnMut() -> T) -> (Duration, T) {
    let mut best = Duration::from_secs(u64::MAX);
    let mut value = body();
    for _ in 0..3 {
        let start = Instant::now();
        value = black_box(body());
        best = best.min(start.elapsed());
    }
    (best, value)
}

/// 确定性的三值样本：三路均匀，`0` 也占三分之一。
#[must_use]
pub fn trits(count: usize, seed: u64) -> Vec<i8> {
    let mut state = seed | 1;
    (0..count)
        .map(|_| {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            match state % 3 {
                0 => -1,
                1 => 0,
                _ => 1,
            }
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn f32_baselines_are_exact_on_integers() {
        let a = [1.0f32, 2.0, 3.0, 4.0];
        let b = [5.0f32, 6.0, 7.0, 8.0];
        let expected = [19.0f32, 22.0, 43.0, 50.0];
        assert_eq!(f32_naive(2, 2, 2, &a, &b), expected);
        assert_eq!(f32_ikj(2, 2, 2, &a, &b), expected);
    }

    #[test]
    fn f32_ikj_skips_zero_scale() {
        let a = [0.0f32, 1.0];
        let b = [1.0f32, 0.0, 0.0, 0.0];
        assert_eq!(f32_ikj(1, 2, 2, &a, &b), vec![0.0, 0.0]);
    }
}
