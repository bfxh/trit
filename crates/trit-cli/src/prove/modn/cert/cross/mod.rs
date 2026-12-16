//! 证书里的项表是**交叉相乘后**的多项式展开：先按 `form` 把两侧归约成要展开的式子，
//! 顺手算出「界够小就是整数恒等」的那个界（与证成时同一个函数，免得两处口径漂移）。

use anyhow::Result;
use serde_json::Value;

use super::super::super::PExpr;
use super::super::super::expr_ops::to_fraction;

mod den;
use super::super::super::source::parse_source;
use super::super::width;

/// 返回 `(要展开的左侧, 要展开的右侧, 系数界)`；`form=cross` 时先做 `a*d` 与 `c*b`。
pub(super) fn normalize(
    certificate: &Value,
    lhs_src: &str,
    rhs_src: &str,
    modulus: u64,
) -> Result<(PExpr, PExpr, Option<u128>)> {
    let (lhs, rhs) = if certificate["form"].as_str() == Some("cross") {
        let (ln, ld) = to_fraction(&parse_source(lhs_src)?);
        let (rn, rd) = to_fraction(&parse_source(rhs_src)?);
        den::guard(&ld, &rd, modulus)?;
        (
            PExpr::Mul(Box::new(ln), Box::new(rd)),
            PExpr::Mul(Box::new(rn), Box::new(ld)),
        )
    } else {
        (parse_source(lhs_src)?, parse_source(rhs_src)?)
    };
    let bound = width::integer_bound(&lhs, &rhs, modulus);
    Ok((lhs, rhs, bound))
}
