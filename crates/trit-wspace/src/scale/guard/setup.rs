//! 模式集合的克隆与排序预处理护栏：`sort_by_key` 会对每个模式重复计算 `specificity`。
use super::MAX_SCALE_WORK;
use crate::error::{Error, Result};
use crate::scale::UnitPattern;
pub(super) fn check(patterns: &[UnitPattern]) -> Result<()> {
    let levels = (usize::BITS - patterns.len().leading_zeros()).max(1) as u128;
    let mut parts = 0u128;
    for part in patterns.iter().flat_map(|pattern| &pattern.parts) {
        parts = parts.saturating_add(match part {
            crate::scale::UnitPart::Any => 1,
            crate::scale::UnitPart::Ranges(ranges) => ranges.len().max(1) as u128,
        });
    }
    let work = parts.saturating_mul(levels.saturating_mul(2).saturating_add(1));
    if work > MAX_SCALE_WORK {
        return Err(Error::Wire(format!(
            "模式集合排序估计工作量 {work} 超过上限 {MAX_SCALE_WORK}（段/范围 {parts}）"
        )));
    }
    Ok(())
}
