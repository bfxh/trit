//! 线格式补丁 edits 数组规模上限：先验上限再分配，挡住短元素长数组放大。

use crate::error::{Error, Result};

pub(super) const MAX_EDITS: usize = 1_000_000;

pub(super) fn check_edits(count: usize) -> Result<()> {
    if count > MAX_EDITS {
        return Err(Error::Wire(format!(
            "补丁 edits 数量 {count} 超过上限 {MAX_EDITS}"
        )));
    }
    Ok(())
}
