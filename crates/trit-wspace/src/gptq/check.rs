//! GPTQ 输入与 scale 有限性检查（从 `gptq.rs` 拆出，守住行数预算）。

use crate::error::{Error, Result};

pub(super) fn finite(values: &[f32], what: &'static str) -> Result<()> {
    if let Some((index, value)) = values
        .iter()
        .enumerate()
        .find(|(_, value)| !value.is_finite())
    {
        return Err(Error::Wire(format!(
            "GPTQ {what} 第 {index} 个元素是 {value}（非有限值）"
        )));
    }
    Ok(())
}

pub(super) fn scale(value: f32, row: usize) -> Result<f32> {
    if !value.is_finite() || value <= 0.0 {
        return Err(Error::InvalidScale { row, value });
    }
    Ok(value)
}
