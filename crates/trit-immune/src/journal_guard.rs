//! journal 写盘闸门：拒绝符号链接、硬链接与非普通文件。
use std::fs::{File, OpenOptions};
use std::io;
use std::path::Path;
pub(crate) fn reject(path: &Path) -> io::Result<()> {
    trit_fsguard::reject_output(path, "日志")
        .map_err(|message| io::Error::new(io::ErrorKind::InvalidInput, message))
}
pub(crate) fn open_append(path: &Path) -> io::Result<File> {
    reject(path)?;
    OpenOptions::new().append(true).open(path)
}
#[cfg(test)]
#[path = "journal_guard_tests.rs"]
mod tests;
