//! 权重补丁生成的工作量与候选规模护栏。

use crate::error::{Error, Result};
use crate::net::Net;

const MAX_DIFF_CANDIDATES: u128 = 1_000_000;
const MAX_EXACT_ALIGN_WORK: u128 = 100_000_000;

pub(super) fn check_diff(from: &Net) -> Result<()> {
    let mut candidates = 0_u128;
    for layer in from.layers() {
        let rows = layer.rows() as u128;
        let cols = layer.cols() as u128;
        let layer_candidates = rows
            .saturating_mul(cols)
            .saturating_add(rows.saturating_mul(2));
        candidates = candidates.saturating_add(layer_candidates);
    }
    if candidates > MAX_DIFF_CANDIDATES {
        return Err(Error::Wire(format!(
            "权重补丁候选编辑估算 {candidates} 超过上限 {MAX_DIFF_CANDIDATES}"
        )));
    }
    Ok(())
}

pub(super) fn check_exact(from: &Net) -> Result<()> {
    let mut work = 0_u128;
    for layer in from.layers() {
        let rows = layer.rows() as u128;
        let cols = (layer.cols() as u128).saturating_add(4);
        let layer_work = rows.saturating_mul(rows).saturating_mul(cols);
        work = work.saturating_add(layer_work);
    }
    if work > MAX_EXACT_ALIGN_WORK {
        return Err(Error::Wire(format!(
            "diff_exact: 行级 gauge 对齐工作量 {work} 超过上限 {MAX_EXACT_ALIGN_WORK}"
        )));
    }
    Ok(())
}
