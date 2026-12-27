//! 公开分配型构造器的面积上限护栏（避免从尺寸直接触发超大分配）。

use super::shape;
use crate::error::{Error, Result};

/// 单层可分配面积上限（与 WSP1 `codec::sizes::MAX_ELEMS` 同口径）。
pub(crate) const MAX_ALLOC_AREA: usize = 1 << 24;

pub(crate) fn checked_alloc_area(rows: usize, cols: usize) -> Result<usize> {
    let area = shape::checked_area(rows, cols)?;
    if area > MAX_ALLOC_AREA {
        return Err(Error::Wire(format!(
            "层面积 {area} 超过分配上限 {MAX_ALLOC_AREA}"
        )));
    }
    Ok(area)
}
