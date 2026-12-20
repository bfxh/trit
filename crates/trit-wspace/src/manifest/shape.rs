//! 清单结构一致性校验（从 `manifest.rs` 拆出，避免 `from_value` 只验 JSON 形状）。

use crate::audit::GENESIS;
use crate::error::{Error, Result};

use super::{MANIFEST_VERSION, ManifestShard};

pub(super) fn check(
    version: u64,
    entries: usize,
    head: u64,
    shards: &[ManifestShard],
) -> Result<()> {
    if version != MANIFEST_VERSION {
        return Err(Error::Audit(format!(
            "manifest 版本 {version}（当前 {MANIFEST_VERSION}）"
        )));
    }
    let mut total = 0usize;
    for (index, item) in shards.iter().enumerate() {
        if item.first_seq != total {
            return Err(Error::Audit(format!(
                "manifest 第 {index} 片 first_seq={}（应为 {total}）",
                item.first_seq
            )));
        }
        total = total
            .checked_add(item.count)
            .ok_or_else(|| Error::Audit("manifest 条数合计溢出".into()))?;
    }
    if total != entries {
        return Err(Error::Audit(format!(
            "manifest 条数={entries}，各片合计 {total}"
        )));
    }
    match shards.last() {
        Some(last) if last.head != head => Err(Error::Audit(format!(
            "manifest head={head:016x}，最后一片 {:016x}",
            last.head
        ))),
        None if head != GENESIS => Err(Error::Audit("空 manifest 的 head 必须是创世值".into())),
        _ => Ok(()),
    }
}
