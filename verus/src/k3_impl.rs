//! 主库 K3 算子实现体；`check_k3_impl.py` 逐字比对 BEGIN/END 块。
use vstd::prelude::*; use crate::k3::Trit;
#[cfg(verus_only)] use crate::k3::{knot, rank, tand, tor};
verus! {
/// 经典异或：任一 `U` 即 `U`；两个已知值相同为 `F`，不同为 `T`。
pub open spec fn txor(a: Trit, b: Trit) -> Trit {
    match (a, b) {
        (Trit::U, _) | (_, Trit::U) => Trit::U, (Trit::T, Trit::T) | (Trit::F, Trit::F) => Trit::F, _ => Trit::T,
    }
}
fn k3_index(t: Trit) -> (r: usize)
    ensures r as int == rank(t), r <= 2,
{ match t { Trit::F => 0usize, Trit::U => 1usize, Trit::T => 2usize } }
fn k3_from_index(i: usize) -> (r: Trit)
    ensures i as int == 0 ==> r == Trit::F, i as int == 1 ==> r == Trit::U, i as int == 2 ==> r == Trit::T,
{ match i { 0 => Trit::F, 1 => Trit::U, 2 => Trit::T, _ => Trit::U } }
fn k3_not(a: Trit) -> (r: Trit)
    ensures r == knot(a),
{ let i = k3_index(a); let j = 2usize - i; let r = k3_from_index(j); proof { assert(r == knot(a)); } r }
fn k3_and(a: Trit, b: Trit) -> (r: Trit)
    ensures r == tand(a, b),
{
    let i = k3_index(a); let j = k3_index(b); let m = if i <= j { i } else { j };
    assert(m <= 2); let r = k3_from_index(m);
    proof { assert(r == tand(a, b)); }
    r
}
fn k3_or(a: Trit, b: Trit) -> (r: Trit)
    ensures r == tor(a, b),
{
    let i = k3_index(a); let j = k3_index(b); let m = if i >= j { i } else { j };
    assert(m <= 2); let r = k3_from_index(m);
    proof { assert(r == tor(a, b)); }
    r
}
fn k3_xor(a: Trit, b: Trit) -> (r: Trit)
    ensures r == txor(a, b),
{
    match (a, b) {
        (Trit::U, _) | (_, Trit::U) => Trit::U, (Trit::T, Trit::T) | (Trit::F, Trit::F) => Trit::F, _ => Trit::T,
    }
}
// BEGIN K3 OPS
pub fn not_impl(a: Trit) -> (r: Trit)
    ensures r == knot(a),
{
    k3_not(a)
}
pub fn bitand_impl(a: Trit, b: Trit) -> (r: Trit)
    ensures r == tand(a, b),
{
    k3_and(a, b)
}
pub fn bitor_impl(a: Trit, b: Trit) -> (r: Trit)
    ensures r == tor(a, b),
{
    k3_or(a, b)
}
pub fn bitxor_impl(a: Trit, b: Trit) -> (r: Trit)
    ensures r == txor(a, b),
{
    k3_xor(a, b)
}
// END K3 OPS
}
