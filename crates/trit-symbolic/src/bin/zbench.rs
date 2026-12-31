//! 速度探针：同一套求解器分别编译到平衡三进制 `TritInt` 与四进制 `QuatInt`，
//! 在 release 模式下测量每次操作的平均纳秒数。
//!
//! 运行：`cargo run --release -p trit-symbolic --bin zbench`
//!
//! 注意：这是测量当前 `Vec<digit>` 实现的微基准，不是「三进制 vs 四进制」的物理上限；
//! 四进制是 2 的幂，进位可直接用位运算，三进制实现仍有查表/定长打包等优化空间。

use std::hint::black_box;
use std::time::{Duration, Instant};
use trit_symbolic::{
    ExactInt, Poly, QuatInt, Rat, TritInt, binomial_in, factorial_in, fibonacci_in,
    solve_linear_2x2_in, solve_quadratic_in,
};

const TARGET: Duration = Duration::from_millis(80);
const ROUNDS: usize = 3;

fn measure_once<F, T>(f: &mut F) -> f64
where
    F: FnMut() -> T,
{
    for _ in 0..50 {
        black_box(f());
    }
    let start = Instant::now();
    let mut iters: u64 = 0;
    let batch: u64 = 16;
    loop {
        for _ in 0..batch {
            black_box(f());
        }
        iters += batch;
        if start.elapsed() >= TARGET || iters >= 20_000_000 {
            break;
        }
    }
    start.elapsed().as_nanos() as f64 / iters as f64
}

/// 取 `ROUNDS` 轮的中位数，降低单次波动。
fn measure<F, T>(mut f: F) -> f64
where
    F: FnMut() -> T,
{
    let mut samples: Vec<f64> = (0..ROUNDS).map(|_| measure_once(&mut f)).collect();
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    samples[samples.len() / 2]
}

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        self.0 = self
            .0
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        self.0
    }
}

fn raw_pairs(seed: u64, n: usize, bound: i64) -> Vec<(i64, i64)> {
    let mut rng = Rng(seed);
    let span = 2 * bound + 1;
    let mut out = Vec::with_capacity(n);
    for _ in 0..n {
        let a = (rng.next() % span as u64) as i64 - bound;
        let b = (rng.next() % span as u64) as i64 - bound;
        out.push((a, b));
    }
    out
}

fn convert_pairs<I: ExactInt>(raw: &[(i64, i64)]) -> Vec<(I, I)> {
    raw.iter()
        .map(|&(a, b)| (I::from_i64(a), I::from_i64(b)))
        .collect()
}

fn bench_int_add<I: ExactInt>(pairs: &[(I, I)]) -> f64 {
    let mut idx = 0usize;
    measure(|| {
        let (a, b) = &pairs[idx & (pairs.len() - 1)];
        idx += 1;
        a.add(b)
    })
}

fn bench_int_mul<I: ExactInt>(pairs: &[(I, I)]) -> f64 {
    let mut idx = 0usize;
    measure(|| {
        let (a, b) = &pairs[idx & (pairs.len() - 1)];
        idx += 1;
        a.mul(b)
    })
}

fn quad_cases() -> Vec<(i64, i64, i64)> {
    let mut out = Vec::new();
    for a in 1..=3i64 {
        for r1 in -3..=2i64 {
            for r2 in (r1 + 1)..=3i64 {
                out.push((a, -a * (r1 + r2), a * r1 * r2));
                if out.len() >= 48 {
                    return out;
                }
            }
        }
    }
    out
}

fn bench_quad<I: ExactInt>(cases: &[(i64, i64, i64)]) -> f64 {
    let mut idx = 0usize;
    measure(|| {
        let (a, b, c) = cases[idx % cases.len()];
        idx += 1;
        solve_quadratic_in::<I>(a, b, c)
    })
}

fn sys_cases() -> Vec<[i64; 6]> {
    vec![
        [1, 1, 35, 2, 4, 94],
        [2, -1, 1, 1, 1, 5],
        [1, 2, 5, 3, 4, 11],
        [4, 1, 9, 1, 3, 8],
        [5, -2, 7, 3, 1, 14],
        [2, 5, -1, 7, 3, 16],
    ]
}

fn bench_sys<I: ExactInt>(cases: &[[i64; 6]]) -> f64 {
    let mut idx = 0usize;
    measure(|| {
        let c = cases[idx % cases.len()];
        idx += 1;
        solve_linear_2x2_in::<I>(c[0], c[1], c[2], c[3], c[4], c[5])
    })
}

fn poly_cases() -> Vec<Vec<i64>> {
    vec![
        vec![-1, 0, 0, 1],
        vec![6, -5, 1],
        vec![1, -3, 2],
        vec![-5, 0, 1],
        vec![-6, 11, -6, 1],
        vec![24, -50, 35, -10, 1],
        vec![1, 0, 1],
    ]
}

fn bench_poly_factor<I: ExactInt>(cases: &[Vec<i64>]) -> f64 {
    let mut idx = 0usize;
    measure(|| {
        let coeffs = &cases[idx % cases.len()];
        idx += 1;
        let p = Poly::<I>::from_i64s(coeffs);
        p.factor_string()
    })
}

fn bench_poly_ops<I: ExactInt>() -> f64 {
    measure(|| {
        let xp1 = Poly::<I>::from_i64s(&[1, 1]);
        let sq = xp1.mul(&xp1);
        sq.derivative()
            .integral()
            .eval(&Rat::<I>::from_i64(2))
            .to_string()
    })
}

fn bench_fib<I: ExactInt>() -> f64 {
    measure(|| fibonacci_in::<I>(120))
}

fn bench_factorial<I: ExactInt>() -> f64 {
    measure(|| factorial_in::<I>(100))
}

fn bench_binomial<I: ExactInt>() -> f64 {
    measure(|| binomial_in::<I>(40, 20))
}

fn row(name: &str, trit: f64, quat: f64) {
    println!(
        "| {:<22} | {:>10.1} | {:>10.1} | {:>7.2}x |",
        name,
        trit,
        quat,
        trit / quat
    );
}

fn main() {
    let add_raw = raw_pairs(0xA11CE, 4096, 1_000_000_000);
    let mul_raw = raw_pairs(0xBEEF, 2048, 1_000_000_000);
    let (add_t, add_q) = (
        convert_pairs::<TritInt>(&add_raw),
        convert_pairs::<QuatInt>(&add_raw),
    );
    let (mul_t, mul_q) = (
        convert_pairs::<TritInt>(&mul_raw),
        convert_pairs::<QuatInt>(&mul_raw),
    );

    let quad = quad_cases();
    let sys = sys_cases();
    let polys = poly_cases();

    println!("| 基准（每次调用） | 平衡三进制 ns/op | 四进制 ns/op | 三/四耗时比 |");
    println!("| --- | ---: | ---: | ---: |");
    row(
        "int_add（±1e9）",
        bench_int_add(&add_t),
        bench_int_add(&add_q),
    );
    row(
        "int_mul（±1e9）",
        bench_int_mul(&mul_t),
        bench_int_mul(&mul_q),
    );
    row(
        "solve_quadratic",
        bench_quad::<TritInt>(&quad),
        bench_quad::<QuatInt>(&quad),
    );
    row(
        "solve_linear_2x2",
        bench_sys::<TritInt>(&sys),
        bench_sys::<QuatInt>(&sys),
    );
    row(
        "poly.factor_string",
        bench_poly_factor::<TritInt>(&polys),
        bench_poly_factor::<QuatInt>(&polys),
    );
    row(
        "poly mul+deriv+int+eval",
        bench_poly_ops::<TritInt>(),
        bench_poly_ops::<QuatInt>(),
    );
    row(
        "fibonacci(120)",
        bench_fib::<TritInt>(),
        bench_fib::<QuatInt>(),
    );
    row(
        "factorial(100)",
        bench_factorial::<TritInt>(),
        bench_factorial::<QuatInt>(),
    );
    row(
        "binomial(40,20)",
        bench_binomial::<TritInt>(),
        bench_binomial::<QuatInt>(),
    );
    println!();
    println!(
        "说明：每轮目标约 {} ms，共 {} 轮取中位数；`三/四耗时比 > 1` 表示四进制实现更快。",
        TARGET.as_millis(),
        ROUNDS
    );
}
