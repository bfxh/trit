//! journal 路径闸门：拒绝符号链接、硬链接与非普通文件，避免追加/替换写跟随到外部文件。
//!
//! 与 `trit_texture::output` 共用 [`trit_fsguard::reject_output`] 的判定口径：
//! 静态链接目标与祖先目录链接都在这里拒绝，真正的原子性由 `save::write` 提供。

use std::io;
use std::path::Path;

pub(crate) fn reject(path: &Path) -> io::Result<()> {
    trit_fsguard::reject_output(path, "日志")
        .map_err(|message| io::Error::new(io::ErrorKind::InvalidInput, message))
}

#[cfg(test)]
#[path = "journal_guard_tests.rs"]
mod tests;
