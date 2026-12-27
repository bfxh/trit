//! DARE 重标度检查：溢出成非有限 scale 时返回错误，不产出不可应用的补丁。

use crate::error::{Error, Result};

pub(super) fn rescale(scale: f32, factor: f32, row: usize) -> Result<Option<f32>> {
    let rescaled = scale * factor;
    if !rescaled.is_finite() {
        return Err(Error::InvalidScale {
            row,
            value: rescaled,
        });
    }
    Ok((rescaled.to_bits() != scale.to_bits()).then_some(rescaled))
}
