//! 赋值点、两侧的值，以及有理值的表示与比较。

use std::fmt;

use trit_mdd::VAR_COUNT;

/// 一个有理数：分子分母对。比较走交叉相乘，一路不做除法。`den == 0` 表示这点无定义。
#[derive(Clone, Copy, Debug)]
pub(in crate::prove) struct Frac {
    pub(in crate::prove) num: i128,
    pub(in crate::prove) den: i128,
}

impl Frac {
    /// 符号归一：分母恒为正，`den == 0` 留给「这点无定义」。
    pub(in crate::prove) fn new(mut num: i128, mut den: i128) -> Option<Self> {
        if den < 0 {
            (num, den) = (num.checked_neg()?, den.checked_neg()?);
        }
        Some(Self { num, den })
    }

    /// 交叉相乘判相等；乘积溢出就是「比不了」。
    pub(in crate::prove) fn same(&self, other: &Frac) -> Option<bool> {
        Some(self.num.checked_mul(other.den)? == other.num.checked_mul(self.den)?)
    }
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

pub(in crate::prove) struct Witness {
    pub(super) point: [i64; VAR_COUNT],
    pub(super) lhs: Frac,
    pub(super) rhs: Frac,
}

impl Witness {
    pub(super) fn at(point: [i64; VAR_COUNT], lhs: Frac, rhs: Frac) -> Self {
        Self { point, lhs, rhs }
    }
}

pub(in crate::prove) use super::ratio::eval;
