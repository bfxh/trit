//! `--check` 的 `Z` 分支先复算：解析两侧、交叉相乘，再各自展开。

use anyhow::Result;
use trit_mdd::{IntExpr, MultiPoly};

use super::super::int::{mul, to_rat};
use super::super::source::parse_source;

/// 交叉相乘后的两侧表达式，以及它们展开后的多项式。
pub(super) fn both(
    lhs_src: &str,
    rhs_src: &str,
) -> Result<(IntExpr, IntExpr, MultiPoly, MultiPoly)> {
    let lhs_rat = to_rat(&parse_source(lhs_src)?);
    let rhs_rat = to_rat(&parse_source(rhs_src)?);
    let lhs = mul(lhs_rat.num, rhs_rat.den);
    let rhs = mul(rhs_rat.num, lhs_rat.den);
    let expanded_lhs = lhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算左侧时{reason}"))?;
    let expanded_rhs = rhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算右侧时{reason}"))?;
    Ok((lhs, rhs, expanded_lhs, expanded_rhs))
}
