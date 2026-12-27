//! 层面积溢出检查（拆自 `net.rs`，避免重复裸乘 `rows * cols`）。

use crate::error::{Error, Result};

pub(crate) fn checked_area(rows: usize, cols: usize) -> Result<usize> {
    if rows == 0 || cols == 0 {
        return Err(Error::EmptyLayer { rows, cols });
    }
    rows.checked_mul(cols)
        .ok_or_else(|| Error::Wire(format!("层形状 {rows}x{cols} 面积溢出")))
}
