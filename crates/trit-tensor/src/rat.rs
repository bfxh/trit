//! 精确有理数：只做验证需要的加、乘与比较，全部 `i128` 加约分，溢出返回 `None`。
//!
//! 为什么不用浮点：证书判定只有「恒等 / 不恒等」两态，`1e-12` 容差会把一个
//! 错一个系数的方案放大成「近似成立」。这里宁可在系数过大时报溢出，也不降级成近似。

use thiserror::Error;

/// 有理数错误。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Error)]
pub enum RatError {
    /// 分母为 0。
    #[error("分母为 0")]
    ZeroDenominator,
    /// 字面量不是整数，也不是 `a/b`。
    #[error("系数必须写成整数或 \"a/b\"")]
    Syntax,
    /// 约分或规整符号后超出 `i128` 范围。
    #[error("有理数超出 i128 表示范围")]
    Overflow,
}

/// 约分后的有理数，分母恒为正。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Rat {
    num: i128,
    den: i128,
}

impl Rat {
    /// 0。
    pub const ZERO: Self = Self { num: 0, den: 1 };
    /// 1。
    pub const ONE: Self = Self { num: 1, den: 1 };

    /// 构造并约分；分母为 0 或规整符号溢出时报错。
    pub fn new(num: i128, den: i128) -> Result<Self, RatError> {
        if den == 0 {
            return Err(RatError::ZeroDenominator);
        }
        if num == 0 {
            return Ok(Self::ZERO);
        }
        let neg = (num < 0) ^ (den < 0);
        let divisor = gcd(num.unsigned_abs(), den.unsigned_abs());
        let n_abs = num.unsigned_abs() / divisor;
        let d_abs = den.unsigned_abs() / divisor;
        let den = i128::try_from(d_abs).map_err(|_| RatError::Overflow)?;
        let num = if neg {
            if n_abs == (i128::MAX as u128) + 1 {
                i128::MIN
            } else {
                -i128::try_from(n_abs).map_err(|_| RatError::Overflow)?
            }
        } else {
            i128::try_from(n_abs).map_err(|_| RatError::Overflow)?
        };
        Ok(Self { num, den })
    }

    /// 解析 `"3"`、`"-2"`、`"1/3"` 这类字面量；不接受小数。
    pub fn parse(text: &str) -> Result<Self, RatError> {
        let text = text.trim();
        let (num, den) = match text.split_once('/') {
            Some((top, bottom)) => (
                top.trim().parse::<i128>().map_err(|_| RatError::Syntax)?,
                bottom
                    .trim()
                    .parse::<i128>()
                    .map_err(|_| RatError::Syntax)?,
            ),
            None => (text.parse::<i128>().map_err(|_| RatError::Syntax)?, 1),
        };
        Self::new(num, den)
    }

    /// 加法；溢出返回 `None`。
    #[must_use]
    pub fn checked_add(self, other: Self) -> Option<Self> {
        let left = self.num.checked_mul(other.den)?;
        let right = other.num.checked_mul(self.den)?;
        let num = left.checked_add(right)?;
        let den = self.den.checked_mul(other.den)?;
        Self::new(num, den).ok()
    }

    /// 乘法；溢出返回 `None`。
    #[must_use]
    pub fn checked_mul(self, other: Self) -> Option<Self> {
        let num = self.num.checked_mul(other.num)?;
        let den = self.den.checked_mul(other.den)?;
        Self::new(num, den).ok()
    }

    /// 是否为 0。
    #[must_use]
    pub fn is_zero(self) -> bool {
        self.num == 0
    }

    /// 是否为 1。
    #[must_use]
    pub fn is_one(self) -> bool {
        self.num == self.den
    }

    /// 分子、分母里较大的二进制位宽（系数规模读数）。
    #[must_use]
    pub fn bits(self) -> u32 {
        let num = self.num.unsigned_abs();
        let den = self.den.unsigned_abs();
        let biggest = num.max(den).max(1);
        u128::BITS - biggest.leading_zeros()
    }
}

impl std::fmt::Display for Rat {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        if self.den == 1 {
            write!(formatter, "{}", self.num)
        } else {
            write!(formatter, "{}/{}", self.num, self.den)
        }
    }
}

fn gcd(left: u128, right: u128) -> u128 {
    let (mut a, mut b) = (left, right);
    while b != 0 {
        let rest = a % b;
        a = b;
        b = rest;
    }
    a.max(1)
}

#[cfg(test)]
#[path = "rat_tests.rs"]
mod tests;
