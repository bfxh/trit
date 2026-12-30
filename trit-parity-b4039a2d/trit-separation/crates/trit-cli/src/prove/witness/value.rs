//! 赋值点两侧的值，以及反例的载体。

use trit_mdd::VAR_COUNT;

use super::frac::Frac;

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
