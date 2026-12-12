//! 编辑校验的边界辅助（从 `ops.rs` 拆出，控制单文件行数）。

use crate::error::{Error, Result};
use crate::net::Net;

/// 取层，越界返回 `OutOfBounds`。
pub(super) fn layer_or_err(net: &Net, layer: usize) -> Result<&crate::net::Layer> {
    net.layer(layer).ok_or(Error::OutOfBounds {
        layer,
        row: 0,
        col: 0,
    })
}

/// 校验 tile 范围与元素数，返回 `rows * cols`。
pub(super) fn validate_tile(
    net: &Net,
    layer: usize,
    row_start: usize,
    rows: usize,
    col_start: usize,
    cols: usize,
) -> Result<usize> {
    let target = layer_or_err(net, layer)?;
    if rows == 0 || cols == 0 {
        return Err(Error::Wire("tile 行列不能为 0".into()));
    }
    let row_end = row_start
        .checked_add(rows)
        .ok_or_else(|| Error::Wire("tile 行范围溢出".into()))?;
    let col_end = col_start
        .checked_add(cols)
        .ok_or_else(|| Error::Wire("tile 列范围溢出".into()))?;
    if row_end > target.rows() || col_end > target.cols() {
        return Err(Error::OutOfBounds {
            layer,
            row: row_end.saturating_sub(1),
            col: col_end.saturating_sub(1),
        });
    }
    rows.checked_mul(cols)
        .ok_or_else(|| Error::Wire("tile 元素数溢出".into()))
}
