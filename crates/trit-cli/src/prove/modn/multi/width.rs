//! 多模的系数界：两侧 1-范数相加、模数乘积、互素检查。
//!
//! 界和乘积都可能超过 `u128`，所以都走 `Wide`；装不下就返回 `None`，界就证不了什么。

use anyhow::Result;

use super::super::super::PExpr;
use super::super::super::expr_ops::to_fraction;
use super::super::super::source::parse_source;
use super::super::wide::Wide;

/// 交叉相乘两侧的系数 1-范数之和：差 `l - r` 的每个系数都不超过它。
pub(in crate::prove) fn bound(left: &str, right: &str) -> Result<Option<Wide>> {
    let (ln, ld) = to_fraction(&parse_source(left)?);
    let (rn, rd) = to_fraction(&parse_source(right)?);
    let side = |a: PExpr, b: PExpr| super::super::wide::l1(&PExpr::Mul(Box::new(a), Box::new(b)));
    Ok(match (side(ln, rd), side(rn, ld)) {
        (Some(a), Some(b)) => a.checked_add(b),
        _ => None,
    })
}

/// 模数乘积。两两互素时它等于最小公倍数：差在每个模数下为 0，等价于差被乘积整除。
/// 384 位装不下就给 `None`（界再也证不了什么）。
pub(in crate::prove) fn product(moduli: &[u64]) -> Option<Wide> {
    moduli
        .iter()
        .try_fold(Wide::ONE, |acc, &m| acc.checked_mul_u64(m))
}

/// 多模读成乘积倍数的前提：两两互素。不互素时乘积比最小公倍数大，界会虚高。
pub(in crate::prove) fn coprime(moduli: &[u64]) -> bool {
    for (i, &a) in moduli.iter().enumerate() {
        for &b in &moduli[(i + 1)..] {
            if gcd_u64(a, b) != 1 {
                return false;
            }
        }
    }
    true
}

fn gcd_u64(a: u64, b: u64) -> u64 {
    if b == 0 { a } else { gcd_u64(b, a % b) }
}
