//! 有理值：分子分母对。比较走交叉相乘，一路不做除法；`den == 0` 表示这点无定义。

use std::fmt;

/// 一个有理数：分子分母对，构造时约到最简，分母恒为正。
#[derive(Clone, Copy, Debug)]
pub(in crate::prove) struct Frac {
    pub(in crate::prove) num: i128,
    pub(in crate::prove) den: i128,
}

impl Frac {
    /// 符号归一 + 约分：分母恒为正，`den == 0` 留给「这点无定义」。
    /// 多项式求值全程 `den == 1`，在这里直接返回，不给网格加一点开销。
    pub(in crate::prove) fn new(num: i128, den: i128) -> Option<Self> {
        if den == 1 {
            return Some(Self { num, den });
        }
        let (mut num, mut den) = (num, den);
        if den < 0 {
            (num, den) = (num.checked_neg()?, den.checked_neg()?);
        }
        if den > 1 {
            let common = greatest_common_divisor(num, den) as i128;
            (num, den) = (num / common, den / common);
        }
        Some(Self { num, den })
    }

    /// 交叉相乘判相等；乘积溢出就是「比不了」。
    pub(in crate::prove) fn same(&self, other: &Frac) -> Option<bool> {
        Some(self.num.checked_mul(other.den)? == other.num.checked_mul(self.den)?)
    }
}

/// 最大公约数走 `unsigned_abs`：`i128::MIN` 的绝对值放不回 `i128`。
#[inline]
fn greatest_common_divisor(a: i128, b: i128) -> u128 {
    let (mut a, mut b) = (a.unsigned_abs(), b.unsigned_abs());
    while b != 0 {
        (a, b) = (b, a % b);
    }
    a.max(1)
}

impl fmt::Display for Frac {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if self.den == 1 {
            write!(f, "{}", self.num)
        } else {
            write!(f, "{}/{}", self.num, self.den)
        }
    }
}

#[cfg(test)]
#[path = "frac_tests.rs"]
mod tests;
