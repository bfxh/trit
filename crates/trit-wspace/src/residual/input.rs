//! 低秩残差构造的输入有限性检查（从 `residual.rs` 拆出，守住行数预算）。

use crate::error::{Error, Result};

/// 权重必须全部有限，scale 必须有限且为正；`groups >= 1`。
pub(super) fn check(weight: &[f32], scales: &[f32], groups: usize) -> Result<()> {
    if let Some((index, value)) = weight
        .iter()
        .enumerate()
        .find(|(_, value)| !value.is_finite())
    {
        return Err(Error::Wire(format!(
            "低秩残差权重第 {index} 个元素是 {value}（非有限值）"
        )));
    }
    for (index, &value) in scales.iter().enumerate() {
        if !value.is_finite() || value <= 0.0 {
            return Err(Error::InvalidScale {
                row: index / groups,
                value,
            });
        }
    }
    Ok(())
}
