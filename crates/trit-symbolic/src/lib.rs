//! 平衡三进制符号求解探针（实验层 `publish = false`）。
//!
//! 搬运 Z-Hive 里**确定性求解**的小核：精确有理数、二次/一次方程、有理根因式分解、
//! 多项式展开/求导/积分、二元一次方程组（鸡兔同笼）、素数、斐波那契、阶乘/组合。
//! 默认整数是 [`TritInt`]（`{-1,0,+1}` 的平衡三进制 digit）；同一套 `Rat`/`Poly`/求解器
//! 也泛型到四进制 [`QuatInt`] 上，用于独立进制的交叉验证（`quat_audit` / `zbench`）。
//!
//! 边界：不是通用 CAS；只覆盖可写成有理系数多项式/一次方程组/整数数量关系的小题型。

#![forbid(unsafe_code)]

pub mod exact;
pub mod exact_int;
pub mod poly;
pub mod quat_int;
pub mod rational;
pub mod trit_int;

pub use exact::{
    binomial, binomial_in, factorial, factorial_in, fibonacci, fibonacci_in, fibonacci_sum,
    fibonacci_sum_in, is_prime,
};
pub use exact_int::ExactInt;
pub use poly::Poly;
pub use quat_int::QuatInt;
pub use rational::Rat;
pub use trit_int::{TritInt, TritIntError};

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum SolveError {
    /// 二次方程无实根。
    NoRealRoots,
    /// 判别式不是完全平方数（根为无理数，本探针不表示）。
    IrrationalRoots,
    /// 线性方程组行列式为零 / 退化。
    Degenerate,
    /// 超出 i128 可表示范围。
    Overflow,
}

/// 泛型版解方程：`a x^2 + b x + c = 0`，整数基可为三进制或四进制；只在有有理根时返回值。
pub fn solve_quadratic_in<I: ExactInt>(a: i64, b: i64, c: i64) -> Result<Vec<Rat<I>>, SolveError> {
    let (at, bt, ct) = (I::from_i64(a), I::from_i64(b), I::from_i64(c));
    if at.is_zero() {
        // 退化为一元一次方程 b x + c = 0。
        if bt.is_zero() {
            return Err(SolveError::Degenerate);
        }
        return Ok(vec![Rat::new(ct.neg(), bt).ok_or(SolveError::Degenerate)?]);
    }
    let four = I::from_i64(4);
    let disc = bt.mul(&bt).sub(&four.mul(&at).mul(&ct));
    if disc.is_negative() {
        return Err(SolveError::NoRealRoots);
    }
    let d: i128 = disc.to_i128().ok_or(SolveError::Overflow)?;
    let s = isqrt_exact(d).ok_or(SolveError::IrrationalRoots)?;
    let st = I::from_i128(s);
    let two_a = I::from_i64(2).mul(&at);
    let n1 = st.sub(&bt);
    let n2 = bt.neg().sub(&st);
    let r1 = Rat::new(n1, two_a.clone()).ok_or(SolveError::Degenerate)?;
    let r2 = Rat::new(n2, two_a).ok_or(SolveError::Degenerate)?;
    if r1 == r2 {
        return Ok(vec![r1]);
    }
    let mut out = vec![r1, r2];
    out.sort_by(|x, y| {
        x.to_f64()
            .partial_cmp(&y.to_f64())
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    Ok(out)
}

/// 解 `a x^2 + b x + c = 0`（平衡三进制）。
pub fn solve_quadratic(a: i64, b: i64, c: i64) -> Result<Vec<Rat<TritInt>>, SolveError> {
    solve_quadratic_in::<TritInt>(a, b, c)
}

/// 解 `a x^2 + b x + c = 0`（四进制，用于交叉审核）。
pub fn solve_quadratic_quat(a: i64, b: i64, c: i64) -> Result<Vec<Rat<QuatInt>>, SolveError> {
    solve_quadratic_in::<QuatInt>(a, b, c)
}

/// 泛型版二元一次方程组：`a x + b y = c`，`d x + e y = f`（Cramer 法则，全精确）。
pub fn solve_linear_2x2_in<I: ExactInt>(
    a: i64,
    b: i64,
    c: i64,
    d: i64,
    e: i64,
    f: i64,
) -> Result<(Rat<I>, Rat<I>), SolveError> {
    let t = |n| I::from_i64(n);
    let (at, bt, ct, dt, et, ft) = (t(a), t(b), t(c), t(d), t(e), t(f));
    let det = at.mul(&et).sub(&bt.mul(&dt));
    if det.is_zero() {
        return Err(SolveError::Degenerate);
    }
    let x_num = ct.mul(&et).sub(&bt.mul(&ft));
    let y_num = at.mul(&ft).sub(&ct.mul(&dt));
    let x = Rat::new(x_num, det.clone()).ok_or(SolveError::Degenerate)?;
    let y = Rat::new(y_num, det).ok_or(SolveError::Degenerate)?;
    Ok((x, y))
}

/// 解二元一次方程组（平衡三进制）。
pub fn solve_linear_2x2(
    a: i64,
    b: i64,
    c: i64,
    d: i64,
    e: i64,
    f: i64,
) -> Result<(Rat<TritInt>, Rat<TritInt>), SolveError> {
    solve_linear_2x2_in::<TritInt>(a, b, c, d, e, f)
}

/// 解二元一次方程组（四进制，用于交叉审核）。
pub fn solve_linear_2x2_quat(
    a: i64,
    b: i64,
    c: i64,
    d: i64,
    e: i64,
    f: i64,
) -> Result<(Rat<QuatInt>, Rat<QuatInt>), SolveError> {
    solve_linear_2x2_in::<QuatInt>(a, b, c, d, e, f)
}

/// 不超过 `n` 的素数个数（u32 精确试除；与 Z-Hive 的 `PRIME_COUNT_LIST` 对拍）。
pub fn prime_count_up_to(n: u32) -> u32 {
    if n < 2 {
        return 0;
    }
    let mut count = 0;
    for x in 2..=n {
        let mut prime = true;
        let mut d = 2u32;
        while d * d <= x {
            if x % d == 0 {
                prime = false;
                break;
            }
            d += 1;
        }
        if prime {
            count += 1;
        }
    }
    count
}

fn isqrt_exact(n: i128) -> Option<i128> {
    if n < 0 {
        return None;
    }
    if n < 2 {
        return Some(n);
    }
    let mut x = (n as f64).sqrt() as i128;
    while (x + 1).checked_mul(x + 1).is_some_and(|sq| sq <= n) {
        x += 1;
    }
    while x.checked_mul(x).is_none_or(|sq| sq > n) {
        x -= 1;
    }
    if x * x == n { Some(x) } else { None }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn roots_to_string(a: i64, b: i64, c: i64) -> Vec<String> {
        solve_quadratic(a, b, c)
            .unwrap()
            .iter()
            .map(ToString::to_string)
            .collect()
    }

    fn norm_quad<I: ExactInt>(
        r: Result<Vec<Rat<I>>, SolveError>,
    ) -> Result<Vec<String>, SolveError> {
        r.map(|v| v.iter().map(ToString::to_string).collect())
    }

    fn norm_sys<I: ExactInt>(
        r: Result<(Rat<I>, Rat<I>), SolveError>,
    ) -> Result<(String, String), SolveError> {
        r.map(|(x, y)| (x.to_string(), y.to_string()))
    }

    #[test]
    fn quadratic_matches_z_hive_samples() {
        assert_eq!(roots_to_string(1, -5, 6), vec!["2", "3"]);
        assert_eq!(roots_to_string(1, 0, -4), vec!["-2", "2"]);
        assert_eq!(roots_to_string(1, -4, 4), vec!["2"]);
        assert_eq!(solve_quadratic(1, 0, 1), Err(SolveError::NoRealRoots));
        assert_eq!(solve_quadratic(1, 0, -2), Err(SolveError::IrrationalRoots));
        // 退化线性：2x - 4 = 0 → x = 2
        assert_eq!(roots_to_string(0, 2, -4), vec!["2"]);
        assert_eq!(solve_quadratic(0, 0, 5), Err(SolveError::Degenerate));
    }

    #[test]
    fn linear_system_matches_chicken_rabbit() {
        // x + y = 35; 2x + 4y = 94  →  x = 23, y = 12
        let (x, y) = solve_linear_2x2(1, 1, 35, 2, 4, 94).unwrap();
        assert_eq!(x.to_string(), "23");
        assert_eq!(y.to_string(), "12");
        assert_eq!(
            solve_linear_2x2(1, 1, 1, 1, 1, 2),
            Err(SolveError::Degenerate)
        );
    }

    #[test]
    fn factor_matches_z_hive_samples() {
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[-1, 0, 0, 1]).factor_string(),
            "(x - 1)·(x^2 + x + 1)"
        );
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[6, -5, 1]).factor_string(),
            "(x - 2)·(x - 3)"
        );
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[1, -3, 2]).factor_string(),
            "2·(x - 1)·(x - 1/2)"
        );
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[-5, 0, 1]).factor_string(),
            "(x^2 - 5)"
        );
    }

    #[test]
    fn quadratic_with_fractional_roots() {
        // 2x^2 - 3x + 1 = 0  →  x = 1/2, 1
        assert_eq!(roots_to_string(2, -3, 1), vec!["1/2", "1"]);
    }

    #[test]
    fn prime_count_matches_z_hive_samples() {
        assert_eq!(prime_count_up_to(100), 25);
        assert_eq!(prime_count_up_to(50), 15);
        assert_eq!(prime_count_up_to(200), 46);
    }

    #[test]
    fn rationals_are_exact_without_float_drift() {
        let third = Rat::from_i64(1).div(&Rat::from_i64(3)).unwrap();
        let sum = third.add(&third).add(&third);
        assert_eq!(sum, Rat::from_i64(1));
        assert_eq!(third.to_ternary_string(), "+/+0");
        let quarter_q = Rat::<QuatInt>::from_i64(1)
            .div(&Rat::<QuatInt>::from_i64(4))
            .unwrap();
        assert_eq!(quarter_q.to_quaternary_string(), "1/10");
    }

    #[test]
    fn quaternary_solver_matches_ternary_on_samples() {
        for (a, b, c) in [
            (1, -5, 6),
            (1, 0, -4),
            (1, -4, 4),
            (2, -3, 1),
            (1, 0, 1),
            (1, 0, -2),
            (0, 2, -4),
            (0, 0, 5),
        ] {
            let t = norm_quad::<TritInt>(solve_quadratic_in(a, b, c));
            let q = norm_quad::<QuatInt>(solve_quadratic_in(a, b, c));
            assert_eq!(t, q, "quad {a},{b},{c}");
        }
        for (a, b, c, d, e, f) in [
            (1, 1, 35, 2, 4, 94),
            (2, -1, 1, 1, 1, 5),
            (1, 2, 5, 3, 4, 11),
            (1, 1, 1, 1, 1, 2),
        ] {
            let t = norm_sys::<TritInt>(solve_linear_2x2_in(a, b, c, d, e, f));
            let q = norm_sys::<QuatInt>(solve_linear_2x2_in(a, b, c, d, e, f));
            assert_eq!(t, q, "sys {a},{b},{c},{d},{e},{f}");
        }
    }

    #[test]
    fn quaternary_solver_matches_ternary_on_random_quadratics() {
        let mut state = 0xD1B5_4A32_D192_ED03u64;
        let mut next = || {
            state = state
                .wrapping_mul(6364136223846793005)
                .wrapping_add(1442695040888963407);
            ((state >> 33) % 25) as i64 - 12
        };
        for _ in 0..1000 {
            let (a, b, c) = (next(), next(), next());
            let t = norm_quad::<TritInt>(solve_quadratic_in(a, b, c));
            let q = norm_quad::<QuatInt>(solve_quadratic_in(a, b, c));
            assert_eq!(t, q, "quad {a},{b},{c}");
        }
    }
}
