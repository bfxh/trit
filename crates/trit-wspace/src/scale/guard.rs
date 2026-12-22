//! 任务缩放的规模护栏：模式匹配与单位索引的重复扫描按最坏工作量拦截。
mod arity;
mod scan;
use super::{ScaleUnit, UnitPart, UnitPattern};
use crate::error::{Error, Result};
use crate::task::TaskVector;
pub(crate) use scan::{MAX_SCAN_LAMBDAS, check_scan_batch};
mod setup;
pub(super) const MAX_SCALE_WORK: u128 = 5_000_000;
pub(super) fn validate_patterns(patterns: &[UnitPattern], arity: usize) -> Result<()> {
    for pattern in patterns {
        if !pattern.lambda.is_finite() {
            return Err(Error::InvalidLambda {
                lambda: pattern.lambda,
            });
        }
    }
    setup::check(patterns)?;
    arity::check(patterns, arity)
}
fn pattern_cost(pattern: &UnitPattern, arity: usize) -> u128 {
    if pattern.parts.len() != arity {
        return 1;
    }
    pattern
        .parts
        .iter()
        .map(|part| match part {
            UnitPart::Any => 1,
            UnitPart::Ranges(ranges) => ranges.len().max(1) as u128,
        })
        .sum()
}
pub(super) fn check_patterns(
    vector: &TaskVector,
    patterns: &[UnitPattern],
    arity: usize,
) -> Result<()> {
    let entries = (vector.edits().len() + vector.scales().len() + vector.bias_f32().len()) as u128;
    let cost: u128 = patterns
        .iter()
        .map(|pattern| pattern_cost(pattern, arity))
        .sum();
    let work = 3u128.saturating_mul(entries).saturating_mul(cost);
    if work > MAX_SCALE_WORK {
        return Err(Error::Wire(format!(
            "任务缩放模式匹配估计工作量 {work} 超过上限 {MAX_SCALE_WORK}（差分条目 {entries}，模式数 {}）",
            patterns.len()
        )));
    }
    Ok(())
}

pub(super) fn check_units(
    vector: &TaskVector,
    dims: &[(usize, usize)],
    unit: ScaleUnit,
) -> Result<()> {
    if matches!(unit, ScaleUnit::Layer) || dims.is_empty() {
        return Ok(());
    }
    let entries = (vector.edits().len() + vector.scales().len() + vector.bias_f32().len()) as u128;
    let work = 2u128
        .saturating_mul(entries)
        .saturating_mul(dims.len() as u128);
    if work > MAX_SCALE_WORK {
        return Err(Error::Wire(format!(
            "任务缩放单位索引估计工作量 {work} 超过上限 {MAX_SCALE_WORK}（差分条目 {entries}，dims {}）",
            dims.len()
        )));
    }
    Ok(())
}
