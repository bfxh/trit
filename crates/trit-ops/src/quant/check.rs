//! 量化入口的输入校验：非正/非有限 scale 与非有限值必须显式报错（#724）。

/// `quantize` / `quantize_with_report` 的输入错误。
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum QuantError {
    /// scale 必须是正有限数。
    InvalidScale(f32),
    /// 第 `index` 个输入不是有限值。
    NonFinite {
        /// 元素下标。
        index: usize,
        /// 原始值。
        value: f32,
    },
}

impl std::fmt::Display for QuantError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::InvalidScale(scale) => write!(formatter, "scale {scale} 不是正有限数"),
            Self::NonFinite { index, value } => {
                write!(formatter, "第 {index} 个输入 {value} 不是有限数")
            }
        }
    }
}

impl std::error::Error for QuantError {}

/// 校验 scale 与全部输入，返回可安全使用的倒数。
pub(super) fn inverse_scale(values: &[f32], scale: f32) -> Result<f32, QuantError> {
    if !scale.is_finite() || scale <= 0.0 {
        return Err(QuantError::InvalidScale(scale));
    }
    for (index, value) in values.iter().enumerate() {
        if !value.is_finite() {
            return Err(QuantError::NonFinite {
                index,
                value: *value,
            });
        }
    }
    Ok(1.0 / scale)
}
