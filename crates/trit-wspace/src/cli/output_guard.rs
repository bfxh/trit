//! CLI 输出闸门：输出目录/文件是符号链接时拒绝，避免写到外部路径。

use std::fs;
use std::path::Path;

pub(crate) fn ensure_dir(path: impl AsRef<Path>) -> Result<(), String> {
    let path = path.as_ref();
    if fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        return Err(format!("{}: 输出目录是符号链接", path.display()));
    }
    fs::create_dir_all(path).map_err(|e| format!("{}: {e}", path.display()))
}

fn reject(path: &Path) -> Result<(), String> {
    if fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        return Err(format!("{}: 输出是符号链接", path.display()));
    }
    Ok(())
}

pub(crate) fn write_text(path: &Path, body: impl AsRef<str>) -> Result<(), String> {
    reject(path)?;
    fs::write(path, body.as_ref()).map_err(|e| format!("{}: {e}", path.display()))
}

pub(crate) fn write_bytes(path: &Path, body: impl AsRef<[u8]>) -> Result<(), String> {
    reject(path)?;
    fs::write(path, body.as_ref()).map_err(|e| format!("{}: {e}", path.display()))
}
