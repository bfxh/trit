//! LowRankGate 索引去重与外积写入工作量上限。

use std::collections::HashSet;

use crate::error::{Error, Result};

/// 单次门控最多写入的笛卡尔积元素数。
pub(super) const MAX_GATE_WRITES: usize = 1_000_000;

pub(super) fn unique(
    values: &[usize],
    bound: usize,
    layer: usize,
    row_axis: bool,
) -> Result<Vec<usize>> {
    let mut out = Vec::new();
    let mut seen = HashSet::new();
    for &index in values {
        if index >= bound {
            let (row, col) = if row_axis { (index, 0) } else { (0, index) };
            return Err(Error::OutOfBounds { layer, row, col });
        }
        if seen.insert(index) {
            out.push(index);
        }
    }
    Ok(out)
}

pub(super) fn check_writes(rows: usize, cols: usize) -> Result<()> {
    let writes = (rows as u128).saturating_mul(cols as u128);
    if writes > MAX_GATE_WRITES as u128 {
        return Err(Error::Wire(format!(
            "LowRankGate 外积写入 {writes} 超过上限 {MAX_GATE_WRITES}"
        )));
    }
    Ok(())
}
