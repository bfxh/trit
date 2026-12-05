//! `Z[x]` 上的整数多项式。
//!
//! 有限域上的残数法是**近似**：在 `GF(3)[x]` 里 `x^3 ≡ x`，在 `GF(2)[x]` 里
//! `(x+1)^128 ≡ x^128+1`——这两条在整数上都**不成立**。所以「证成」到底证的是
//! 哪个环，必须由后端说清楚。
//!
//! 这里的后端是 `Z[x]`：系数是 `i128`，恒等就是恒等，没有模数、没有特征。
//! 代价是必须展开——`Z` 上没有 `x^p = x` 之类的恒等式可以折叠，展开是唯一
//! 规范形式。但这正好把「展开会不会爆」变成一个可回答的问题：系数一旦越过
//! `i128`，判定就报 `Overflow`，而不是给出一个悄悄错掉的结论。
//!
//! 于是三层后端各管一段：
//!
//! | 后端 | 判的是什么 | 代价 |
//! | --- | --- | --- |
//! | `Z[x]` | 整数恒等（最强） | 必须展开，系数受 `i128` 限制 |
//! | `GF(3)[x]` | 模 3 恒等 | 不展开，快 |
//! | `GF(2^k)[x]` | 特征 2 恒等 | 不展开，快 |
//!
//! 蕴含关系是单向的：`Z[x]` 上成立 ⇒ 每个有限域上都成立；反过来不成立。
//! 所以有限域上的「证伪」在 `Z` 上一定成立（反例模下去仍然不等），而有限域上的
//! 「证成」不能直接搬到 `Z`。

use std::fmt;

/// 整数多项式运算的失败原因。
///
/// 只有一种：系数越过 `i128`。这不是「算错了」，而是「这个后端回答不了」——
/// 上层应当把它当成 `Unknown` 转述，而不是猜一个结果。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct IntOverflow {
    /// 越界的系数所在的次数（估算位置，用于报错文案）。
    pub degree: usize,
}

impl fmt::Display for IntOverflow {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "整数系数在 x^{} 附近越过 i128 上限（约 1.7e38）",
            self.degree
        )
    }
}

impl std::error::Error for IntOverflow {}

/// `Z[x]` 上的多项式：`i128` 系数，低次在前，尾部零已去掉。
#[derive(Debug, Clone, PartialEq, Eq, Hash, Default)]
pub struct IntPoly {
    coeffs: Vec<i128>,
}

impl IntPoly {
    /// 从系数构造（低次在前）。尾部零会被去掉，不报错——零多项式就是空系数表。
    pub fn from_coeffs(coeffs: &[i128]) -> Self {
        let mut poly = Self {
            coeffs: coeffs.to_vec(),
        };
        poly.trim();
        poly
    }

    /// 零多项式。
    pub fn zero() -> Self {
        Self { coeffs: Vec::new() }
    }

    /// 常数 1。
    pub fn one() -> Self {
        Self { coeffs: vec![1] }
    }

    /// 变量 `x`。
    pub fn x() -> Self {
        Self { coeffs: vec![0, 1] }
    }

    /// 常数项。
    pub fn constant(value: i128) -> Self {
        Self::from_coeffs(&[value])
    }

    fn trim(&mut self) {
        while self.coeffs.last() == Some(&0) {
            self.coeffs.pop();
        }
    }

    /// 是否为零多项式。
    pub fn is_zero(&self) -> bool {
        self.coeffs.is_empty()
    }

    /// 次数；零多项式没有次数。
    pub fn degree(&self) -> Option<usize> {
        self.coeffs.len().checked_sub(1)
    }

    /// 某一项的系数，越界为 0。
    pub fn coeff(&self, degree: usize) -> i128 {
        self.coeffs.get(degree).copied().unwrap_or(0)
    }

    /// 系数表（低次在前，无尾部零）。
    pub fn coeffs(&self) -> &[i128] {
        &self.coeffs
    }

    /// 项数。
    pub fn len(&self) -> usize {
        self.coeffs.len()
    }

    /// 是否没有任何项（等价于零多项式）。
    pub fn is_empty(&self) -> bool {
        self.coeffs.is_empty()
    }

    /// 和。
    pub fn add(&self, other: &Self) -> Result<Self, IntOverflow> {
        let len = self.coeffs.len().max(other.coeffs.len());
        let mut out = Vec::with_capacity(len);
        for degree in 0..len {
            let sum = self
                .coeff(degree)
                .checked_add(other.coeff(degree))
                .ok_or(IntOverflow { degree })?;
            out.push(sum);
        }
        Ok(Self::from_coeffs(&out))
    }

    /// 差。
    pub fn sub(&self, other: &Self) -> Result<Self, IntOverflow> {
        self.add(&other.neg()?)
    }

    /// 取负。
    pub fn neg(&self) -> Result<Self, IntOverflow> {
        let mut out = Vec::with_capacity(self.coeffs.len());
        for (degree, &coeff) in self.coeffs.iter().enumerate() {
            out.push(coeff.checked_neg().ok_or(IntOverflow { degree })?);
        }
        Ok(Self::from_coeffs(&out))
    }

    /// 积。朴素卷积——`Z` 上没法像有限域那样靠模数把次数压回去，
    /// 但系数表规模由输入次数决定，虚指数场景下也只是几百项。
    pub fn mul(&self, other: &Self) -> Result<Self, IntOverflow> {
        if self.is_zero() || other.is_zero() {
            return Ok(Self::zero());
        }
        let len = self.coeffs.len() + other.coeffs.len() - 1;
        let mut out = vec![0i128; len];
        for (i, &lhs) in self.coeffs.iter().enumerate() {
            if lhs == 0 {
                continue;
            }
            for (j, &rhs) in other.coeffs.iter().enumerate() {
                if rhs == 0 {
                    continue;
                }
                let degree = i + j;
                let term = lhs
                    .checked_mul(rhs)
                    .and_then(|value| out[degree].checked_add(value))
                    .ok_or(IntOverflow { degree })?;
                out[degree] = term;
            }
        }
        Ok(Self::from_coeffs(&out))
    }

    /// 非负整数次幂，快速幂。
    ///
    /// 平方时跳过最后一次已经超过指数的自乘，避免把 `(x+1)^100` 的中间量
    /// 抬到 `^128` 再误报溢出。
    pub fn pow(&self, exp: usize) -> Result<Self, IntOverflow> {
        let mut acc = Self::one();
        let mut square = self.clone();
        let mut remaining = exp;
        while remaining > 0 {
            if remaining & 1 == 1 {
                acc = acc.mul(&square)?;
            }
            remaining >>= 1;
            if remaining > 0 {
                square = square.mul(&square)?;
            }
        }
        Ok(acc)
    }

    /// 首个两侧系数不同的次数，连同两侧的值。相等返回 `None`。
    pub fn first_difference(&self, other: &Self) -> Option<(usize, i128, i128)> {
        let len = self.coeffs.len().max(other.coeffs.len());
        for degree in 0..len {
            let lhs = self.coeff(degree);
            let rhs = other.coeff(degree);
            if lhs != rhs {
                return Some((degree, lhs, rhs));
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn trims_trailing_zeros() {
        let poly = IntPoly::from_coeffs(&[1, 2, 0, 0]);
        assert_eq!(poly.coeffs(), &[1, 2]);
        assert_eq!(poly.degree(), Some(1));
        assert!(IntPoly::from_coeffs(&[0, 0]).is_zero());
        assert_eq!(IntPoly::zero().degree(), None);
    }

    #[test]
    fn binomial_expansion_matches_pascal() {
        // (x + 1)^4 = x^4 + 4x^3 + 6x^2 + 4x + 1
        let base = IntPoly::from_coeffs(&[1, 1]);
        let expanded = base.pow(4).expect("小规模展开");
        assert_eq!(expanded.coeffs(), &[1, 4, 6, 4, 1]);
    }

    #[test]
    fn negative_coefficients_survive() {
        // (x - 1)^2 = x^2 - 2x + 1
        let base = IntPoly::from_coeffs(&[-1, 1]);
        let expanded = base.pow(2).expect("小规模展开");
        assert_eq!(expanded.coeffs(), &[1, -2, 1]);
    }

    #[test]
    fn difference_locates_first_mismatch() {
        let lhs = IntPoly::from_coeffs(&[1, 2, 1]);
        let rhs = IntPoly::from_coeffs(&[1, 2, 2]);
        assert_eq!(lhs.first_difference(&rhs), Some((2, 1, 2)));
        assert_eq!(lhs.first_difference(&lhs), None);
        // 一侧更长时，缺的项按 0 比。
        let longer = IntPoly::from_coeffs(&[1, 2, 1, 5]);
        assert_eq!(lhs.first_difference(&longer), Some((3, 0, 5)));
    }

    #[test]
    fn overflow_is_reported_not_wrapped() {
        // (x + 1)^200 的中间系数 C(200,100) 约 9e58，远超 i128。
        let base = IntPoly::from_coeffs(&[1, 1]);
        let err = base.pow(200).expect_err("必须报溢出");
        assert!(err.degree > 0, "溢出位置应停在中间次数上");
    }

    #[test]
    fn pow_skips_pointless_last_square() {
        // (x+1)^128 的最大系数 C(128,64) ≈ 2.4e37，仍在 i128 内；
        // 若平方到 ^256 再乘，就会在这个用例上误报溢出。
        let base = IntPoly::from_coeffs(&[1, 1]);
        let expanded = base.pow(128).expect("128 次二项展开应在 i128 内");
        assert_eq!(expanded.degree(), Some(128));
        let middle = expanded.coeff(64);
        assert!(middle > 0);
        assert!(middle < i128::MAX / 2);
    }
}
