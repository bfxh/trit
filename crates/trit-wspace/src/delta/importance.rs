//! f32 差分幅度：用 f64 计算，避免两个有限极值的差在 f32 中溢出成 inf。

pub(super) fn weight(tuned: f32, base: f32) -> f64 {
    (f64::from(tuned) - f64::from(base)).abs()
}

pub(super) fn bias(base: Option<&[f32]>, tuned: Option<&[f32]>, row: usize) -> f64 {
    match (base, tuned) {
        (Some(left), Some(right)) => (f64::from(right[row]) - f64::from(left[row])).abs(),
        _ => 1.0,
    }
}
