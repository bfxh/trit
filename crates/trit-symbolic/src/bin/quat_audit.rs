//! 四进制交叉审核：把同一批整数、有理数、多项式与求解器任务分别跑在
//! 平衡三进制 `TritInt` 与四进制 `QuatInt` 上，逐项比对，任何不一致都会记 FAIL。
//!
//! 运行：`cargo run --release -p trit-symbolic --bin quat_audit`

use trit_symbolic::{
    ExactInt, Poly, QuatInt, Rat, SolveError, TritInt, binomial_in, factorial_in, fibonacci_in,
    fibonacci_sum_in, solve_linear_2x2_in, solve_quadratic_in,
};

struct Audit {
    checks: usize,
    fails: usize,
}

impl Audit {
    fn new() -> Self {
        Self {
            checks: 0,
            fails: 0,
        }
    }

    fn check(&mut self, ok: bool, msg: impl FnOnce() -> String) {
        self.checks += 1;
        if !ok {
            self.fails += 1;
            if self.fails <= 20 {
                eprintln!("  FAIL: {}", msg());
            }
        }
    }
}

struct Rng(u64);

impl Rng {
    fn next_u64(&mut self) -> u64 {
        self.0 = self
            .0
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        self.0
    }

    /// `lo..=hi` 内的 i64。
    fn range(&mut self, lo: i64, hi: i64) -> i64 {
        let span = (i128::from(hi) - i128::from(lo) + 1) as u128;
        lo + ((u128::from(self.next_u64()) % span) as i64)
    }
}

fn norm_quad<I: ExactInt>(a: i64, b: i64, c: i64) -> Result<Vec<String>, SolveError> {
    solve_quadratic_in::<I>(a, b, c).map(|v| v.iter().map(ToString::to_string).collect())
}

fn norm_sys<I: ExactInt>(
    a: i64,
    b: i64,
    c: i64,
    d: i64,
    e: i64,
    f: i64,
) -> Result<(String, String), SolveError> {
    solve_linear_2x2_in::<I>(a, b, c, d, e, f).map(|(x, y)| (x.to_string(), y.to_string()))
}

fn poly_summary<I: ExactInt>(coeffs: &[i64]) -> (String, String, String, String, String) {
    let p = Poly::<I>::from_i64s(coeffs);
    let value = p.eval(&Rat::<I>::from_i64(2)).to_string();
    (
        p.format(),
        p.factor_string(),
        p.derivative().format(),
        p.integral().format(),
        value,
    )
}

fn main() {
    let mut audit = Audit::new();

    // 1) 整数：三进制 vs 四进制 vs i128
    let mut rng = Rng(0x1234_5678_9ABC_DEF0);
    for i in 0..20_000 {
        let bound = if i % 2 == 0 {
            1_000_000_000i64
        } else {
            1_000_000i64
        };
        let (a, b) = (rng.range(-bound, bound), rng.range(-bound, bound));
        let (ta, tb) = (TritInt::from_i64(a), TritInt::from_i64(b));
        let (qa, qb) = (QuatInt::from_i64(a), QuatInt::from_i64(b));
        let sum = i128::from(a) + i128::from(b);
        let diff = i128::from(a) - i128::from(b);
        let prod = i128::from(a) * i128::from(b);
        audit.check(ta.add(&tb).to_i128() == Some(sum), || {
            format!("trit {a}+{b}")
        });
        audit.check(qa.add(&qb).to_i128() == Some(sum), || {
            format!("quat {a}+{b}")
        });
        audit.check(ta.sub(&tb).to_i128() == Some(diff), || {
            format!("trit {a}-{b}")
        });
        audit.check(qa.sub(&qb).to_i128() == Some(diff), || {
            format!("quat {a}-{b}")
        });
        audit.check(ta.mul(&tb).to_i128() == Some(prod), || {
            format!("trit {a}*{b}")
        });
        audit.check(qa.mul(&qb).to_i128() == Some(prod), || {
            format!("quat {a}*{b}")
        });
        audit.check(ta.cmp_signed(&tb) == a.cmp(&b), || {
            format!("trit cmp {a},{b}")
        });
        audit.check(qa.cmp_signed(&qb) == a.cmp(&b), || {
            format!("quat cmp {a},{b}")
        });
        audit.check(
            TritInt::from_ternary_str(&ta.to_ternary_string()) == Ok(ta.clone()),
            || format!("trit base roundtrip {a}"),
        );
        audit.check(
            QuatInt::from_base4_str(&qa.to_base4_string()) == Some(qa.clone()),
            || format!("quat base roundtrip {a}"),
        );
    }
    for (a, b) in [
        (0i64, 0i64),
        (1, -1),
        (i64::MAX, i64::MIN),
        (i64::MIN, i64::MAX),
        (13, -13),
        (255, 256),
        (-123_456_789, 987_654_321),
    ] {
        let (ta, tb) = (TritInt::from_i64(a), TritInt::from_i64(b));
        let (qa, qb) = (QuatInt::from_i64(a), QuatInt::from_i64(b));
        let sum = i128::from(a) + i128::from(b);
        let prod = i128::from(a) * i128::from(b);
        audit.check(ta.add(&tb).to_i128() == Some(sum), || {
            format!("edge trit {a}+{b}")
        });
        audit.check(qa.add(&qb).to_i128() == Some(sum), || {
            format!("edge quat {a}+{b}")
        });
        audit.check(ta.mul(&tb).to_i128() == Some(prod), || {
            format!("edge trit {a}*{b}")
        });
        audit.check(qa.mul(&qb).to_i128() == Some(prod), || {
            format!("edge quat {a}*{b}")
        });
    }

    // 2) 二次方程与二元一次方程组
    let mut quad_cases = 0usize;
    for _ in 0..3_000 {
        let a = rng.range(-20, 20);
        let b = rng.range(-20, 20);
        let c = rng.range(-20, 20);
        let t = norm_quad::<TritInt>(a, b, c);
        let q = norm_quad::<QuatInt>(a, b, c);
        audit.check(t == q, || format!("quad {a},{b},{c}: {t:?} != {q:?}"));
        quad_cases += 1;
    }
    let mut sys_cases = 0usize;
    for _ in 0..2_000 {
        let (a, b, c) = (rng.range(-15, 15), rng.range(-15, 15), rng.range(-15, 15));
        let (d, e, f) = (rng.range(-15, 15), rng.range(-15, 15), rng.range(-15, 15));
        let t = norm_sys::<TritInt>(a, b, c, d, e, f);
        let q = norm_sys::<QuatInt>(a, b, c, d, e, f);
        audit.check(t == q, || {
            format!("sys {a},{b},{c},{d},{e},{f}: {t:?} != {q:?}")
        });
        sys_cases += 1;
    }

    // 3) 多项式：求值/因式分解/求导/积分
    let mut poly_cases = 0usize;
    for _ in 0..400 {
        let deg = rng.range(1, 4) as usize;
        let mut coeffs: Vec<i64> = (0..=deg).map(|_| rng.range(-5, 5)).collect();
        if coeffs[deg] == 0 {
            coeffs[deg] = 1;
        }
        let t = poly_summary::<TritInt>(&coeffs);
        let q = poly_summary::<QuatInt>(&coeffs);
        audit.check(t == q, || format!("poly {coeffs:?}: {t:?} != {q:?}"));
        poly_cases += 1;
    }
    for coeffs in [
        vec![-1, 0, 0, 1],
        vec![6, -5, 1],
        vec![1, -3, 2],
        vec![-5, 0, 1],
        vec![1, 2, 1],
    ] {
        let t = poly_summary::<TritInt>(&coeffs);
        let q = poly_summary::<QuatInt>(&coeffs);
        audit.check(t == q, || format!("poly fixed {coeffs:?}: {t:?} != {q:?}"));
        poly_cases += 1;
    }

    // 4) 数列/组合
    let mut seq_checks = 0usize;
    for n in 0..=120u32 {
        audit.check(
            fibonacci_in::<TritInt>(n).to_i128() == fibonacci_in::<QuatInt>(n).to_i128(),
            || format!("fib {n}"),
        );
        audit.check(
            fibonacci_sum_in::<TritInt>(n).to_i128() == fibonacci_sum_in::<QuatInt>(n).to_i128(),
            || format!("fibsum {n}"),
        );
        seq_checks += 2;
    }
    for n in 0..=30u32 {
        audit.check(
            factorial_in::<TritInt>(n).to_i128() == factorial_in::<QuatInt>(n).to_i128(),
            || format!("fact {n}"),
        );
        seq_checks += 1;
    }
    for n in 0..=25u32 {
        for k in 0..=n {
            audit.check(
                binomial_in::<TritInt>(n, k).to_i128() == binomial_in::<QuatInt>(n, k).to_i128(),
                || format!("C({n},{k})"),
            );
            seq_checks += 1;
        }
    }

    println!("== trit-symbolic 四进制交叉审核 ==");
    println!(
        "整数随机对: 20000；二次方程: {quad_cases}；二元方程组: {sys_cases}；多项式: {poly_cases}；数列/组合检查: {seq_checks}"
    );
    println!(
        "TOTAL checks: {}, mismatches: {}",
        audit.checks, audit.fails
    );
    if audit.fails == 0 {
        println!("RESULT: PASS（三进制与四进制逐项一致）");
    } else {
        println!("RESULT: FAIL");
        std::process::exit(1);
    }
}
