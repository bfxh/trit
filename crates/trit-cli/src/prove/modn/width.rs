//! 系数界：模 `n` 下的「相等」什么时候能读成整数恒等。
//!
//! 逐项差 `c_i` 满足 `c_i ≡ 0 (mod n)`。只要 `|c_i| < n`，它就只能是 0——所以一个足够
//! 小的系数界，就够把模结论搬回整数。界沿表达式树用系数 1-范数累加：`Add` 相加、
//! `Mul` 相乘、`Pow` 乘方。估松了只是升级不了，不会错。

use crate::prove::PExpr;

/// 系数 1-范数的上界；`u128` 装不下就返回 `None`（界太大，升级不了）。
pub(super) fn l1(expr: &PExpr) -> Option<u128> {
    match expr {
        PExpr::Const(value) => Some(u128::from(value.unsigned_abs())),
        PExpr::Var(_) => Some(1),
        PExpr::Add(a, b) | PExpr::Sub(a, b) => l1(a)?.checked_add(l1(b)?),
        PExpr::Mul(a, b) => l1(a)?.checked_mul(l1(b)?),
        PExpr::Neg(inner) => l1(inner),
        PExpr::Pow(base, exp) => l1(base)?.checked_pow(*exp),
        PExpr::Div(a, b) => l1(a)?.checked_mul(l1(b)?),
    }
}

/// 交叉相乘两侧的界加起来（`P = l - r`，系数不超过两个 1-范数之和）。
/// 只有界小于模数时才有意义：那时「模下相等」可以直接读成整数恒等。
pub(super) fn integer_bound(l: &PExpr, r: &PExpr, modulus: u64) -> Option<u128> {
    let total = l1(l)?.checked_add(l1(r)?)?;
    (total < u128::from(modulus)).then_some(total)
}

#[cfg(test)]
#[path = "width_tests.rs"]
mod tests;
