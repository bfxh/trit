//! WSP2 索引读取入口的几何与行块守卫。
//!
//! `BlockIndex` / `LayerIndex` / `RowBlock` 字段公开：手工构造的索引可以绕过
//! `from_json` 的几何校验，直接进入读路径会造成容量溢出 panic 或越界切片。
//! 这里在取层时按 `geom::check_layer` 重算本层几何，并用二分查找定位行块，
//! 避免伪造多块索引把逐块读取退化成 O(块数²)。

use crate::error::{Error, Result};

use super::geom;
use super::index::{BlockIndex, LayerIndex, RowBlock};
/// 取目标层并校验本层几何。
pub(super) fn layer(index: &BlockIndex, at: usize) -> Result<&LayerIndex> {
    let info = index.layers.get(at).ok_or_else(|| {
        Error::Wire(format!(
            "层号 {at} 越界（索引共 {} 层）",
            index.layers.len()
        ))
    })?;
    super::anchor::check_layout(index)?;
    geom::check_layer(info, index.source_bytes)?;
    Ok(info)
}

/// 行块按行递增且连续覆盖 `0..rows`（几何校验保证），二分定位。
pub(super) fn block_for_row(info: &LayerIndex, row: usize) -> Result<&RowBlock> {
    let position = info
        .row_blocks
        .partition_point(|block| block.row_end <= row);
    info.row_blocks
        .get(position)
        .filter(|block| row >= block.row_start && row < block.row_end)
        .ok_or_else(|| Error::Wire(format!("行 {row} 不在任何块内")))
}
