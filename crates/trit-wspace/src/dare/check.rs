//! DARE 参数前置检查：丢弃率与块大小进入装载/扫描前统一判定。

use crate::error::{Error, Result};

/// 丢弃率必须是有限数且在 `[0, 1)`。
pub(crate) fn rate(rate: f32) -> Result<()> {
    if !rate.is_finite() || !(0.0..1.0).contains(&rate) {
        return Err(Error::InvalidRate { rate });
    }
    Ok(())
}

/// 块大小必须为正整数。
pub(crate) fn block(block: usize) -> Result<()> {
    if block == 0 {
        return Err(Error::InvalidBlock { block });
    }
    Ok(())
}
