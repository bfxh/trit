//! 裁决记录的安全落盘闸门：拒绝符号链接、硬链接与非普通文件。
use std::path::Path;
pub(crate) fn reject_symlink(p: &Path) -> Result<(), String> {
    let old = || format!("拒绝写入 {}：目标已存在且不是普通文件", p.display());
    let plain = std::fs::symlink_metadata(p).is_ok_and(|m| !m.is_file());
    trit_fsguard::reject_output(p, "复核记录").map_err(|e| if plain { old() } else { e })
}
