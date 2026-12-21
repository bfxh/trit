//! 模式集合的克隆与排序预处理护栏：`sort_by_key` 会对每个模式重复计算 `specificity`。

use crate::error::{Error, Result};
use crate::scale::UnitPattern;

use super::MAX_SCALE_WORK;

pub(super) fn check(patterns: &[UnitPattern]) -> Result<()> {
    let levels = (usize::BITS - patterns.len().leading_zeros()).max(1) as u128;
    let parts = patterns.iter().fold(0u128, |sum, pattern| {
        sum.saturating_add(pattern.parts.len() as u128)
    });
    let work = parts.saturating_mul(levels.saturating_mul(2).saturating_add(1));
    if work > MAX_SCALE_WORK {
        return Err(Error::Wire(format!(
            "模式集合排序估计工作量 {work} 超过上限 {MAX_SCALE_WORK}（模式数 {}，分段总数 {parts}）",
            patterns.len()
        )));
    }
    Ok(())
}
