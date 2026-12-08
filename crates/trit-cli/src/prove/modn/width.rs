//! 模 `n` 下的「相等」什么时候能读成整数恒等。
//!
//! 逐项差 `c_i` 满足 `c_i ≡ 0 (mod n)`。只要 `|c_i| < n`，它就只能是 0——所以一个足够
//! 小的系数界，就够把模结论搬回整数。界本身在 `wide` 里沿表达式树估，这里只负责和模数
//! 比一次。估松了只是升级不了，不会错。

use super::wide::{Wide, l1};
use crate::prove::PExpr;

/// 交叉相乘两侧的界加起来（`P = l - r`，系数不超过两个 1-范数之和）。
/// 只有界小于模数时才有意义：那时「模下相等」可以直接读成整数恒等。
pub(super) fn integer_bound(l: &PExpr, r: &PExpr, modulus: u64) -> Option<u128> {
    let total = l1(l)?.checked_add(l1(r)?)?;
    if total < Wide::from_u128(u128::from(modulus)) {
        total.to_u128()
    } else {
        None
    }
}

#[cfg(test)]
#[path = "width_tests.rs"]
mod tests;
