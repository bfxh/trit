//! `TriVec` F₃ 线性接口的真实负载基准（同输入、同输出）。
//!
//! - MDD 精确 MOD3 奇偶（对应 `trit-mdd/examples/mod3_parity.rs` 的 residue/planes）：
//!   `TriVec::sum_mod3` vs 逐元素字节标量；
//! - F₃ 线性草图（32 行随机权重）：`TriVec::dot_mod3` vs 字节标量 vs 2-bit 字节 LUT
//!   （二进制 CPU 式基线）。
//!
//! 运行：`cargo bench -p trit-ops --bench packed_f3`

use std::hint::black_box;
use std::time::Instant;

use trit_core::{Ternary, TriVec};

const ROUNDS: usize = 5;

fn med_ns(iters: usize, mut op: impl FnMut()) -> f64 {
    op();
    let mut samples = Vec::with_capacity(ROUNDS);
    for _ in 0..ROUNDS {
        let t0 = Instant::now();
        for _ in 0..iters {
            op();
        }
        samples.push(t0.elapsed().as_nanos() as f64 / iters as f64);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).expect("计时值非 NaN"));
    samples[ROUNDS / 2]
}

fn digits(len: usize, seed: u64) -> Vec<u8> {
    let mut state = 0x9E37_79B9_7F4A_7C15u64 ^ seed;
    (0..len)
        .map(|_| {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            (state % 3) as u8
        })
        .collect()
}

fn ternary(digits: &[u8]) -> Vec<Ternary> {
    digits
        .iter()
        .map(|&d| match d {
            1 => Ternary::True,
            2 => Ternary::Unknown,
            _ => Ternary::False,
        })
        .collect()
}

fn scalar_sum(xs: &[u8]) -> u8 {
    let mut acc = 0u32;
    for &x in xs {
        acc += u32::from(x);
    }
    (acc % 3) as u8
}

fn scalar_dot(xs: &[u8], ws: &[u8]) -> u8 {
    let mut acc = 0u32;
    for (&x, &w) in xs.iter().zip(ws) {
        acc += u32::from(x) * u32::from(w);
    }
    (acc % 3) as u8
}

/// 2-bit/ trit：每字节 4 个 trit，低 2 位是第 0 个；未使用槽补 0。
fn pack2(xs: &[u8]) -> Vec<u8> {
    xs.chunks(4)
        .map(|chunk| {
            let mut byte = 0u8;
            for (i, &x) in chunk.iter().enumerate() {
                byte |= x << (2 * i);
            }
            byte
        })
        .collect()
}

/// 256×256：两字节各 4 个 2-bit trit 的逐位点积模 3。
fn build_lut4() -> Vec<u8> {
    let mut lut = vec![0u8; 256 * 256];
    for xb in 0..256usize {
        for wb in 0..256usize {
            let mut sum = 0u32;
            for lane in 0..4 {
                let x = (xb >> (2 * lane)) & 3;
                let w = (wb >> (2 * lane)) & 3;
                sum += (x * w) as u32;
            }
            lut[(xb << 8) | wb] = (sum % 3) as u8;
        }
    }
    lut
}

fn lut_dot(xs: &[u8], ws: &[u8], lut: &[u8]) -> u8 {
    let mut acc = 0u32;
    for (&x, &w) in xs.iter().zip(ws) {
        acc += u32::from(lut[((x as usize) << 8) | w as usize]);
    }
    (acc % 3) as u8
}

fn ternary_digit(t: Ternary) -> u8 {
    match t {
        Ternary::False => 0,
        Ternary::True => 1,
        Ternary::Unknown => 2,
    }
}

fn main() {
    println!("TriVec F₃ 线性接口基准（每项 {ROUNDS} 轮取中位，同输入同输出）");

    // 1) MDD 精确 MOD3：65536 个三值符号的和 mod 3。
    let n_sum = 1usize << 16;
    let xs = digits(n_sum, 1);
    let tv = TriVec::from_ternary(&ternary(&xs));
    let expected = scalar_sum(&xs);
    assert_eq!(ternary_digit(tv.sum_mod3()), expected);
    let packed_sum = med_ns(2_000, || {
        black_box(tv.sum_mod3());
    });
    let scalar_sum_ns = med_ns(2_000, || {
        black_box(scalar_sum(black_box(&xs)));
    });
    println!(
        "mdd_mod3      n={:<7} TriVec {:>9.0} ns  scalar {:>9.0} ns  speedup {:>5.2}x",
        n_sum,
        packed_sum,
        scalar_sum_ns,
        scalar_sum_ns / packed_sum
    );

    // 2) F₃ 线性草图：32 行随机权重 × 16384 个 trit。
    let n = 16_384usize;
    let rows = 32usize;
    let x_digits = digits(n, 2);
    let x = TriVec::from_ternary(&ternary(&x_digits));
    let x2 = pack2(&x_digits);
    let w_digits: Vec<Vec<u8>> = (0..rows).map(|r| digits(n, 100 + r as u64)).collect();
    let w_vecs: Vec<TriVec> = w_digits
        .iter()
        .map(|d| TriVec::from_ternary(&ternary(d)))
        .collect();
    let w2s: Vec<Vec<u8>> = w_digits.iter().map(|d| pack2(d)).collect();
    let lut = build_lut4();

    let expected_sketch: Vec<u8> = w_digits.iter().map(|w| scalar_dot(&x_digits, w)).collect();
    let check_packed: Vec<u8> = w_vecs
        .iter()
        .map(|w| ternary_digit(x.dot_mod3(w)))
        .collect();
    let check_lut: Vec<u8> = w2s.iter().map(|w| lut_dot(&x2, w, &lut)).collect();
    assert_eq!(check_packed, expected_sketch, "packed sketch");
    assert_eq!(check_lut, expected_sketch, "lut sketch");

    let packed_ns = med_ns(100, || {
        let mut out = [0u8; 32];
        for (i, w) in w_vecs.iter().enumerate() {
            out[i] = ternary_digit(x.dot_mod3(black_box(w)));
        }
        black_box(out);
    });
    let scalar_ns = med_ns(100, || {
        let mut out = [0u8; 32];
        for (i, w) in w_digits.iter().enumerate() {
            out[i] = scalar_dot(black_box(&x_digits), black_box(w));
        }
        black_box(out);
    });
    let lut_ns = med_ns(100, || {
        let mut out = [0u8; 32];
        for (i, w) in w2s.iter().enumerate() {
            out[i] = lut_dot(black_box(&x2), black_box(w), black_box(&lut));
        }
        black_box(out);
    });
    println!(
        "f3_sketch     n={} rows={}  TriVec {:>9.0} ns  scalar {:>9.0} ns  lut2 {:>9.0} ns  vs scalar {:>5.2}x  vs lut2 {:>5.2}x",
        n,
        rows,
        packed_ns,
        scalar_ns,
        lut_ns,
        scalar_ns / packed_ns,
        lut_ns / packed_ns
    );
}
