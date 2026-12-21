//! 行 absmean：f32 求和快路径，有限大权重溢出时以 f64 求和兜底。

pub(crate) fn absmean_scale(values: &[f32]) -> f32 {
    let sum = values.iter().map(|value| value.abs()).sum::<f32>();
    if sum.is_finite() {
        sum / values.len() as f32
    } else {
        (values
            .iter()
            .map(|value| f64::from(value.abs()))
            .sum::<f64>()
            / values.len() as f64) as f32
    }
}
