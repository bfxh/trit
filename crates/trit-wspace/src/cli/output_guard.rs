//! CLI 输出闸门：输出目录/文件是符号链接、硬链接或非普通文件时拒绝。

use std::path::Path;

pub(crate) fn ensure_dir(path: impl AsRef<Path>) -> Result<(), String> {
    trit_fsguard::dir::ensure_dir(path.as_ref(), "输出目录")
}

pub(crate) fn write_text(path: &Path, body: impl AsRef<str>) -> Result<(), String> {
    trit_fsguard::save::write(path, body.as_ref(), "输出")
}

pub(crate) fn write_bytes(path: &Path, body: impl AsRef<[u8]>) -> Result<(), String> {
    trit_fsguard::save::write(path, body.as_ref(), "输出")
}

#[cfg(test)]
#[path = "output_guard_tests.rs"]
mod tests;
