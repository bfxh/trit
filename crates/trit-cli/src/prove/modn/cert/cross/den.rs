//! 交叉相乘的前置判定：语句含除法时，分母必须是模 `p` 下处处非零的常数，
//! 且 `p` 必须是素数——否则 `a * d ≡ c * b` 不再承载 `a / b = c / d`。

use anyhow::{Result, bail};
use trit_mdd::expand;

use super::super::super::super::PExpr;
use super::super::super::ast::to_expr;

/// 语句含除法时，分母必须是模 `p` 下处处非零的常数，且 `p` 必须是素数——
/// 否则 `a*d ≡ c*b` 不再承载 `a/b = c/d`。
pub(super) fn guard(lhs_den: &PExpr, rhs_den: &PExpr, modulus: u64) -> Result<()> {
    if is_one(lhs_den) && is_one(rhs_den) {
        return Ok(());
    }
    if !is_prime(modulus) {
        bail!("语句含除法，交叉相乘只在模素数下等价；{modulus} 不是素数，拒复核");
    }
    for (side, den) in [("左侧", lhs_den), ("右侧", rhs_den)] {
        let poly = expand(&to_expr(den)?, modulus)
            .map_err(|error| anyhow::anyhow!("展开{side}分母失败：{error}"))?;
        if poly.is_zero() {
            bail!("{side}分母在模 {modulus} 下恒为零，证书没有意义，拒复核");
        }
    }
    Ok(())
}

/// 常量 1 的写法：整式 `1`。
fn is_one(expr: &PExpr) -> bool {
    matches!(expr, PExpr::Const(1))
}

/// 试除到 `√n` 判素；`n < 2` 不素。
pub(super) fn is_prime(modulus: u64) -> bool {
    if modulus < 2 {
        return false;
    }
    if modulus.is_multiple_of(2) {
        return modulus == 2;
    }
    let mut divisor = 3;
    while divisor * divisor <= modulus {
        if modulus.is_multiple_of(divisor) {
            return false;
        }
        divisor += 2;
    }
    true
}
