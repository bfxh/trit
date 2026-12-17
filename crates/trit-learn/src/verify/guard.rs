//! 裁决记录的安全落盘闸门：拒绝符号链接、硬链接与非普通文件。

use std::path::Path;

pub(crate) fn reject_symlink(path: &Path) -> Result<(), String> {
    trit_fsguard::reject_output(path, "复核记录").map_err(|error| {
        if std::fs::symlink_metadata(path).is_ok_and(|meta| !meta.is_file()) {
            format!("拒绝写入 {}：目标已存在且不是普通文件", path.display())
        } else {
            error
        }
    })
}
