//! 主库 `crates/trit-core/src/value.rs` 的 K3 算子实现体。
//! `// BEGIN/END K3 OPS` 之间的函数体由 `scripts/check_k3_impl.py` 与主库逐字比对。
use vstd::prelude::*;
use crate::k3::Trit;
#[cfg(verus_only)]
use crate::k3::{knot, tand, tor};
verus! {
impl Trit {
    pub fn index(self) -> (r: usize)
        ensures
            self == Trit::F <==> r == 0,
            self == Trit::U <==> r == 1,
            self == Trit::T <==> r == 2,
            r <= 2,
    {
        match self { Trit::F => 0, Trit::U => 1, Trit::T => 2 }
    }
    pub fn from_index(i: usize) -> (r: Trit)
        ensures
            i == 0 ==> r == Trit::F,
            i == 1 ==> r == Trit::U,
            i == 2 ==> r == Trit::T,
            i > 2 ==> r == Trit::U,
    {
        match i { 0 => Trit::F, 1 => Trit::U, 2 => Trit::T, _ => Trit::U }
    }
}
// BEGIN K3 OPS
impl Trit {
    pub fn not_impl(a: Trit) -> (r: Trit)
        ensures r == knot(a),
    {
        // False(0) <-> True(2), Unknown(1) stays 1: exactly 2 - index.
        Self::from_index(2 - a.index())
    }
    pub fn bitand_impl(a: Trit, b: Trit) -> (r: Trit)
        ensures r == tand(a, b),
    {
        // Kleene AND is the lattice meet: False < Unknown < True.
        Self::from_index(a.index().min(b.index()))
    }
    pub fn bitor_impl(a: Trit, b: Trit) -> (r: Trit)
        ensures r == tor(a, b),
    {
        // Kleene OR is the lattice join: False < Unknown < True.
        Self::from_index(a.index().max(b.index()))
    }
    pub fn bitxor_impl(a: Trit, b: Trit) -> (r: Trit)
        ensures r == txor(a, b),
    {
        match (a, b) {
            (Trit::U, _) | (_, Trit::U) => Trit::U,
            (Trit::T, Trit::T) | (Trit::F, Trit::F) => Trit::F,
            _ => Trit::T,
        }
    }
}
// END K3 OPS
}
