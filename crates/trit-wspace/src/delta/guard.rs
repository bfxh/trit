//! 权重差分的候选规模护栏：在构造三值层与候选向量前拒绝形状放大。

use crate::error::{Error, Result};

const MAX_DIFF_CELLS: u128 = 1_000_000;

pub(super) fn check(rows: usize, cols: usize) -> Result<()> {
    let cells = (rows as u128)
        .saturating_mul(cols as u128)
        .saturating_add(rows as u128);
    if cells > MAX_DIFF_CELLS {
        return Err(Error::Wire(format!(
            "权重差分候选计算量 {cells} 超过上限 {MAX_DIFF_CELLS}（形状 {rows}×{cols}）"
        )));
    }
    Ok(())
}
