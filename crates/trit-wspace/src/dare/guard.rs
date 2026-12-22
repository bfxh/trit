//! DARE 候选编辑规模护栏：扫描并生成补丁前先按每层
//! `rows × cols + 2 × rows`（trit / 偏置 / scale 坐标上限）累计估算。

use crate::error::{Error, Result};
use crate::net::Net;

const MAX_DARE_CANDIDATES: u128 = 1_000_000;

pub(super) fn check(base: &Net) -> Result<()> {
    let mut candidates = 0_u128;
    for layer in base.layers() {
        let rows = layer.rows() as u128;
        let cols = layer.cols() as u128;
        candidates = candidates.saturating_add(
            rows.saturating_mul(cols)
                .saturating_add(rows.saturating_mul(2)),
        );
    }
    if candidates > MAX_DARE_CANDIDATES {
        return Err(Error::Wire(format!(
            "DARE 差分候选编辑估算 {candidates} 超过上限 {MAX_DARE_CANDIDATES}"
        )));
    }
    Ok(())
}
