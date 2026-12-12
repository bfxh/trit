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

    /// 构造并约分；分母为 0 报错。
    pub fn new(num: i128, den: i128) -> Result<Self, RatError> {
        if den == 0 {
            return Err(RatError::ZeroDenominator);
        }
        let mut value = Self { num, den };
        value.reduce();
        Ok(value)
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

    fn reduce(&mut self) {
        if self.num == 0 {
            self.den = 1;
            return;
        }
        let divisor = gcd(self.num.unsigned_abs(), self.den.unsigned_abs()) as i128;
        self.num /= divisor;
        self.den /= divisor;
        if self.den < 0 {
            self.num = -self.num;
            self.den = -self.den;
        }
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
mod tests {
    use super::*;

    #[test]
    fn parses_and_reduces() {
        assert_eq!(
            Rat::parse("3/6").expect("合法"),
            Rat::new(1, 2).expect("合法")
        );
        assert_eq!(
            Rat::parse("-4").expect("合法"),
            Rat::new(-4, 1).expect("合法")
        );
        assert_eq!(Rat::parse("0/7").expect("合法"), Rat::ZERO);
        assert_eq!(Rat::parse("1.5"), Err(RatError::Syntax));
        assert_eq!(Rat::parse("1/0"), Err(RatError::ZeroDenominator));
    }

    #[test]
    fn adds_and_multiplies() {
        let half = Rat::new(1, 2).expect("合法");
        let third = Rat::new(1, 3).expect("合法");
        assert_eq!(
            half.checked_add(third).expect("不溢出"),
            Rat::new(5, 6).expect("合法")
        );
        assert_eq!(
            half.checked_mul(third).expect("不溢出"),
            Rat::new(1, 6).expect("合法")
        );
        assert!(half.checked_add(third).expect("不溢出").to_string() == "5/6");
    }

    #[test]
    fn reports_overflow_instead_of_wrapping() {
        let big = Rat::new(i128::MAX, 1).expect("合法");
        assert!(big.checked_add(Rat::ONE).is_none());
        assert!(big.checked_mul(big).is_none());
    }

    #[test]
    fn counts_bits() {
        assert_eq!(Rat::ONE.bits(), 1);
        assert_eq!(Rat::new(-3, 4).expect("合法").bits(), 3);
    }
}
