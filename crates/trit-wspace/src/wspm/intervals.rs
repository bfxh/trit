//! WSPM 条目 blob 区间校验：两两不相交、不早于条目表末尾、不越出载荷段（issue #631）。
//! 修前只比对载荷上界与条目区间重叠，blob 起点可落在 header / entry 表内。

use super::entry::ModelEntry;
use crate::error::{Error, Result};

/// 校验所有条目 blob 区间互不相交、不早于 `entries_end`，且不越出载荷段。
pub(super) fn check(entries: &[ModelEntry], entries_end: u64, payload_end: u64) -> Result<()> {
    let mut intervals: Vec<(u64, u64, &ModelEntry)> = entries
        .iter()
        .map(|entry| {
            let end = entry
                .offset
                .checked_add(entry.len)
                .ok_or_else(|| Error::Wire(format!("`{}` 区间溢出", entry.name)))?;
            if entry.offset < entries_end {
                return Err(Error::Wire(format!(
                    "`{}` blob 指向条目表内（offset {} 早于 {}）",
                    entry.name, entry.offset, entries_end
                )));
            }
            if end > payload_end {
                return Err(Error::Wire(format!(
                    "`{}` blob 越界（offset {} len {}）",
                    entry.name, entry.offset, entry.len
                )));
            }
            Ok((entry.offset, end, entry))
        })
        .collect::<Result<Vec<_>>>()?;
    intervals.sort_by_key(|(start, _, _)| *start);

    for pair in intervals.windows(2) {
        let (_, prev_end, prev) = &pair[0];
        let (next_start, next_end, next) = &pair[1];
        if prev_end > next_start {
            return Err(Error::Wire(format!(
                "条目 `{}` 区间 {}..{} 与条目 `{}` 区间 {}..{} 重叠",
                prev.name, prev.offset, prev_end, next.name, next.offset, next_end
            )));
        }
    }
    Ok(())
}
