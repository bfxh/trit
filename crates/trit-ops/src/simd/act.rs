//! Q8 激活量化的输入校验（#725）：非 32 倍数与非有限值都不再静默降级。

/// `quantize_act_q8` 的输入错误。
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum ActQuantError {
    /// 长度不是 32 的倍数，尾部无法按整块量化。
    NotAligned {
        /// 实际长度。
        len: usize,
    },
    /// 第 `index` 个输入不是有限值。
    NonFinite {
        /// 元素下标。
        index: usize,
        /// 原始值。
        value: f32,
    },
}

impl std::fmt::Display for ActQuantError {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::NotAligned { len } => {
                write!(formatter, "激活长度 {len} 不是 32 的倍数")
            }
            Self::NonFinite { index, value } => {
                write!(formatter, "第 {index} 个激活 {value} 不是有限数")
            }
        }
    }
}

impl std::error::Error for ActQuantError {}

/// 把 f32 激活量化成 Q8（每 32 元素一个 scale），供 Q4 基线使用。
pub fn quantize_act_q8(x: &[f32]) -> Result<(Vec<i8>, Vec<f32>), ActQuantError> {
    check(x)?;
    let nb = x.len() / 32;
    let mut qs = vec![0i8; nb * 32];
    let mut ds = vec![0.0f32; nb];
    for b in 0..nb {
        let seg = &x[b * 32..(b + 1) * 32];
        let amax = seg.iter().fold(0.0f32, |a, v| a.max(v.abs()));
        let d = if amax > 0.0 { amax / 127.0 } else { 0.0 };
        ds[b] = d;
        let inv = if d > 0.0 { 1.0 / d } else { 0.0 };
        for i in 0..32 {
            qs[b * 32 + i] = (seg[i] * inv).round().clamp(-127.0, 127.0) as i8;
        }
    }
    Ok((qs, ds))
}

/// 校验长度与有限性。
pub(super) fn check(values: &[f32]) -> Result<(), ActQuantError> {
    if !values.len().is_multiple_of(32) {
        return Err(ActQuantError::NotAligned { len: values.len() });
    }
    for (index, value) in values.iter().enumerate() {
        if !value.is_finite() {
            return Err(ActQuantError::NonFinite {
                index,
                value: *value,
            });
        }
    }
    Ok(())
}
