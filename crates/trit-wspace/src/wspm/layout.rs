//! WSPM blob 区间布局校验：按起点排序后检查重叠、前导间隙、相邻间隙与尾部未覆盖字节。
use super::entry::ModelEntry;
use crate::error::{Error, Result};
pub(super) fn check(
    intervals: &[(u64, u64, &ModelEntry)],
    entries_end: u64,
    payload_end: u64,
) -> Result<()> {
    let mut sorted = intervals.to_vec();
    sorted.sort_by_key(|(start, _, _)| *start);
    for pair in sorted.windows(2) {
        let (_, prev_end, prev) = &pair[0];
        let (next_start, next_end, next) = &pair[1];
        if prev_end > next_start {
            return Err(Error::Wire(format!(
                "条目 `{}` 区间 {}..{} 与条目 `{}` 区间 {}..{} 重叠",
                prev.name, prev.offset, prev_end, next.name, next.offset, next_end
            )));
        }
    }
    let mut cursor = entries_end;
    for (start, end, entry) in &sorted {
        if *start != cursor {
            return Err(Error::Wire(format!(
                "条目 `{}` 前有未覆盖间隙（期望 {cursor}，实际 {start}）",
                entry.name
            )));
        }
        cursor = *end;
    }
    if cursor != payload_end {
        return Err(Error::Wire(format!(
            "WSPM 载荷尾部有 {} 字节未覆盖",
            payload_end - cursor
        )));
    }
    Ok(())
}
