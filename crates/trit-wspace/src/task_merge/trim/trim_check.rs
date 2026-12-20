//! TIES trim 参数校验（从 `trim.rs` 拆出，守住行数预算）。

use crate::error::{Error, Result};

use super::{TrimOptions, TrimTop};

pub(super) fn validate(trim: &TrimOptions) -> Result<()> {
    if !trim.margin.is_finite() || trim.margin < 0.0 {
        return Err(Error::Wire(format!(
            "TIES margin {} 必须是有限非负数",
            trim.margin
        )));
    }
    if let Some(TrimTop::Fraction(ratio)) = trim.top
        && (!ratio.is_finite() || ratio < 0.0)
    {
        return Err(Error::Wire(format!(
            "TIES Fraction 比率 {ratio} 必须是有限非负数"
        )));
    }
    Ok(())
}
