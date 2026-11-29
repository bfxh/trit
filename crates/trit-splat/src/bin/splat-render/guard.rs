//! 渲染输出的安全落盘闸门：拒绝符号链接与非普通文件。

use std::path::Path;

pub(crate) fn reject_symlink(path: &Path) -> Result<(), String> {
    match std::fs::symlink_metadata(path) {
        Ok(meta) if !meta.is_file() => Err(format!(
            "拒绝写入 {}：目标已存在且不是普通文件",
            path.display()
        )),
        _ => Ok(()),
    }
}

#[cfg(test)]
#[path = "guard_tests.rs"]
mod tests;
