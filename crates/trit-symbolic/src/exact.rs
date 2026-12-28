//! 数论/组合/数列的精确整数小核：默认返回 [`TritInt`]（平衡三进制），
//! 同时提供 `*_in<I: ExactInt>` 泛型版本，可在四进制 [`crate::QuatInt`] 上做同一套计算。
//!
//! 这一层不依赖权重，也不经过浮点；大整数会按对应进制的 digit 自动变长，
//! 但 `to_i64`/`to_i128` 在超出目标范围时返回 `None`。

use crate::exact_int::ExactInt;
use crate::trit_int::TritInt;

/// 第 `n` 个斐波那契数（`F_0 = 0, F_1 = 1`），指定进制。
pub fn fibonacci_in<I: ExactInt>(n: u32) -> I {
    let mut a = I::zero();
    let mut b = I::one();
    for _ in 0..n {
        let next = a.add(&b);
        a = b;
        b = next;
    }
    a
}

/// 前 `n` 个斐波那契数之和：`F_1 + ... + F_n`（`F_1 = F_2 = 1`），指定进制。
pub fn fibonacci_sum_in<I: ExactInt>(n: u32) -> I {
    let mut a = I::zero();
    let mut b = I::one();
    let mut sum = I::zero();
    for _ in 0..n {
        sum = sum.add(&b);
        let next = a.add(&b);
        a = b;
        b = next;
    }
    sum
}

/// `n!`，指定进制。
pub fn factorial_in<I: ExactInt>(n: u32) -> I {
    let mut acc = I::one();
    for k in 2..=n {
        acc = acc.mul_i64(i64::from(k));
    }
    acc
}

/// 组合数 `C(n, k)`，Pascal 加法递推（不需要除法），指定进制。
pub fn binomial_in<I: ExactInt>(n: u32, k: u32) -> I {
    if k > n {
        return I::zero();
    }
    let k = k.min(n - k) as usize;
    let mut row = vec![I::zero(); k + 1];
    row[0] = I::one();
    for i in 1..=(n as usize) {
        for j in (1..=k.min(i)).rev() {
            let sum = row[j].add(&row[j - 1]);
            row[j] = sum;
        }
    }
    row[k].clone()
}

/// 第 `n` 个斐波那契数（平衡三进制）。
pub fn fibonacci(n: u32) -> TritInt {
    fibonacci_in::<TritInt>(n)
}

/// 前 `n` 个斐波那契数之和（平衡三进制）。
pub fn fibonacci_sum(n: u32) -> TritInt {
    fibonacci_sum_in::<TritInt>(n)
}

/// `n!`（平衡三进制）。
pub fn factorial(n: u32) -> TritInt {
    factorial_in::<TritInt>(n)
}

/// 组合数 `C(n, k)`（平衡三进制）。
pub fn binomial(n: u32, k: u32) -> TritInt {
    binomial_in::<TritInt>(n, k)
}

/// 精确素性判定（u64 试除）。
pub fn is_prime(n: u64) -> bool {
    if n < 2 {
        return false;
    }
    if n % 2 == 0 {
        return n == 2;
    }
    let mut d = 3u64;
    while d * d <= n {
        if n.is_multiple_of(d) {
            return false;
        }
        d += 2;
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::quat_int::QuatInt;

    #[test]
    fn fibonacci_and_sum_are_exact() {
        let vals: Vec<i64> = (0..=10).map(|n| fibonacci(n).to_i64().unwrap()).collect();
        assert_eq!(vals, vec![0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55]);
        assert_eq!(fibonacci_sum(10).to_i64(), Some(143));
        assert_eq!(fibonacci_sum(5).to_i64(), Some(12));
    }

    #[test]
    fn factorial_and_binomial_match_known_values() {
        assert_eq!(factorial(5).to_i64(), Some(120));
        assert_eq!(factorial(20).to_i128(), Some(2_432_902_008_176_640_000));
        assert_eq!(binomial(6, 2).to_i64(), Some(15));
        assert_eq!(binomial(5, 2).to_i64(), Some(10));
        assert_eq!(binomial(5, 0).to_i64(), Some(1));
        assert_eq!(binomial(3, 5), TritInt::zero());
        assert_eq!(binomial(30, 15).to_i64(), Some(155_117_520));
    }

    #[test]
    fn primality_checks_small_values() {
        for p in [2u64, 3, 5, 7, 97, 101, 9973] {
            assert!(is_prime(p), "{p}");
        }
        for c in [0u64, 1, 4, 9, 91, 100, 561] {
            assert!(!is_prime(c), "{c}");
        }
    }

    #[test]
    fn quaternary_sequences_match_ternary() {
        for n in 0..=25u32 {
            assert_eq!(
                fibonacci_in::<TritInt>(n).to_i128(),
                fibonacci_in::<QuatInt>(n).to_i128()
            );
            assert_eq!(
                fibonacci_sum_in::<TritInt>(n).to_i128(),
                fibonacci_sum_in::<QuatInt>(n).to_i128()
            );
        }
        for n in 0..=30u32 {
            assert_eq!(
                factorial_in::<TritInt>(n).to_i128(),
                factorial_in::<QuatInt>(n).to_i128()
            );
        }
        for n in 0..=20u32 {
            for k in 0..=n {
                assert_eq!(
                    binomial_in::<TritInt>(n, k).to_i128(),
                    binomial_in::<QuatInt>(n, k).to_i128()
                );
            }
        }
        assert_eq!(fibonacci_in::<QuatInt>(10).to_i64(), Some(55));
        assert_eq!(fibonacci_sum_in::<QuatInt>(10).to_i64(), Some(143));
    }
}
