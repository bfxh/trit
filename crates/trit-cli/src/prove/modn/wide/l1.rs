//! 系数 1-范数的上界。

use super::Wide;
use crate::prove::PExpr;

/// `Add` 相加、`Mul` 相乘、`Pow` 乘方，`Div` 按乘算（宁可估松，只丢升级机会，不会放过错）。
/// 320 位也装不下就返回 `None`，那表示「太大，证不了」。
pub(crate) fn l1(expr: &PExpr) -> Option<Wide> {
    match expr {
        PExpr::Const(value) => Some(Wide::from_u128(u128::from(value.unsigned_abs()))),
        PExpr::Var(_) => Some(Wide::ONE),
        PExpr::Add(a, b) | PExpr::Sub(a, b) => l1(a)?.checked_add(l1(b)?),
        PExpr::Mul(a, b) => l1(a)?.checked_mul(l1(b)?),
        PExpr::Neg(inner) => l1(inner),
        PExpr::Pow(base, exp) => l1(base)?.checked_pow(*exp),
        PExpr::Div(a, b) => l1(a)?.checked_mul(l1(b)?),
    }
}
