//! CLI 落盘工具：临时文件 + 改名（文本与二进制共用）。

use std::fs;

#[path = "fsutil/replace.rs"]
mod replace;

pub(crate) fn atomic_write(path: &str, text: &str) -> Result<(), String> {
    atomic_write_bytes(path, text.as_bytes())
}

pub(crate) fn atomic_write_bytes(path: &str, bytes: &[u8]) -> Result<(), String> {
    let temp = format!("{path}.tmp-{}", std::process::id());
    fs::write(&temp, bytes).map_err(|error| format!("{temp}: {error}"))?;
    replace::replace_file(&temp, path)
}
