//! WSPM 条目 blob 区间入口：构造区间并交给 layout 校验不相交与完整覆盖（issue #631）。
use super::entry::ModelEntry;
use crate::error::{Error, Result};
/// 校验所有条目的 blob 区间不早于 `entries_end`、不越出 `payload_end`，且互不相交、无间隙。
pub(super) fn check(entries: &[ModelEntry], entries_end: u64, payload_end: u64) -> Result<()> {
    let intervals: Vec<(u64, u64, &ModelEntry)> = entries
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
    super::layout::check(&intervals, entries_end, payload_end)
}
