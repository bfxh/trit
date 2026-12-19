//! WSP2 块索引行块表校验：连续覆盖、trits 区间边界与写侧偏移/长度公式。

use super::{add, overflow};
use crate::error::{Error, Result};
use crate::wsp2::index::LayerIndex;

pub(super) fn check(info: &LayerIndex, rows: usize, trits_end: usize) -> Result<()> {
    let mut expected_start = 0usize;
    for block in &info.row_blocks {
        if block.row_start != expected_start
            || block.row_start >= block.row_end
            || block.row_end > rows
        {
            return Err(Error::Wire(format!(
                "索引层 {} 行块 {}..{} 未连续覆盖 0..{rows}",
                info.index, block.row_start, block.row_end
            )));
        }
        expected_start = block.row_end;
        let block_end = add(block.trits_offset, block.trits_len)?;
        if block.trits_offset < info.trits_offset || block_end > trits_end {
            return Err(Error::Wire(format!(
                "索引层 {} 行块 {}..{} trits 区间 {}..{} 越出本层 trits 区 {}..{}",
                info.index,
                block.row_start,
                block.row_end,
                block.trits_offset,
                block_end,
                info.trits_offset,
                trits_end
            )));
        }
        let first = block
            .row_start
            .checked_mul(info.cols)
            .ok_or_else(|| overflow("trits"))?
            / 4;
        let last = block
            .row_end
            .checked_mul(info.cols)
            .ok_or_else(|| overflow("trits"))?
            .div_ceil(4);
        let want_offset = add(info.trits_offset, first)?;
        let want_len = last.checked_sub(first).ok_or_else(|| overflow("trits"))?;
        if block.trits_offset != want_offset || block.trits_len != want_len {
            return Err(Error::Wire(format!(
                "索引层 {} 行块 {}..{} 的 trits 偏移/长度与层公式不符",
                info.index, block.row_start, block.row_end
            )));
        }
    }
    if expected_start != rows {
        return Err(Error::Wire(format!(
            "索引层 {} 行块覆盖到 {expected_start}，层有 {rows} 行",
            info.index
        )));
    }
    Ok(())
}
