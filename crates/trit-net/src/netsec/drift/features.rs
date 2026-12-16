//! 逐特征归因（从 `drift.rs` 拆出）：三值占比的绝对变化超阈值即记录。

use super::types::{BandReading, FeatureShift};

/// 一个 band 的逐特征归因结果。
pub enum Attribution {
    /// 两边都带读数且维数一致：给出超阈值的条目（可为空）。
    Ok(Vec<FeatureShift>),
    /// 维数不一致：fail-closed，交给调用方拼结构性理由。
    DimensionMismatch { baseline: usize, current: usize },
    /// 至少一侧缺 `feature_hist`：逐特征归因不可用，只做 band 级对账。
    Unavailable,
}

/// 状态字面量：与 `[False, Unknown, True]` 三列一一对应。
const STATES: [&str; 3] = ["F", "X", "T"];

#[must_use]
pub fn attribute(base: &BandReading, now: &BandReading, max_delta: f64) -> Attribution {
    let (Some(before), Some(after)) = (&base.feature_hist, &now.feature_hist) else {
        return Attribution::Unavailable;
    };
    if before.len() != after.len() {
        return Attribution::DimensionMismatch {
            baseline: before.len(),
            current: after.len(),
        };
    }
    let mut shifts = Vec::new();
    for (feature, (left, right)) in before.iter().zip(after).enumerate() {
        for (k, state) in STATES.iter().copied().enumerate() {
            let delta = right[k] - left[k];
            if delta.abs() > max_delta {
                shifts.push(FeatureShift {
                    feature,
                    state,
                    delta,
                });
            }
        }
    }
    Attribution::Ok(shifts)
}
