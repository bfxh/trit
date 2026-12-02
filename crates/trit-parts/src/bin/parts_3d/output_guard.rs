//! parts-3d 输出闸门：目录是符号链接时拒绝；文件再由 `trit-fsguard` 拒绝
//! 符号链接、非普通文件与硬链接，避免写穿到包外路径。

use std::fs;
use std::path::Path;

pub(crate) fn ensure_dir(path: impl AsRef<Path>) -> Result<(), String> {
    let path = path.as_ref();
    if fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        return Err(format!("{}: 输出目录是符号链接", path.display()));
    }
    fs::create_dir_all(path).map_err(|e| format!("{}: {e}", path.display()))
}

pub(crate) fn reject(path: impl AsRef<Path>) -> Result<(), String> {
    trit_fsguard::reject_output(path.as_ref(), "输出")
}
pub(crate) fn write_bytes(path: impl AsRef<Path>, body: impl AsRef<[u8]>) -> Result<(), String> {
    let path = path.as_ref();
    reject(path)?;
    fs::write(path, body.as_ref()).map_err(|e| format!("{}: {e}", path.display()))
}

#[cfg(test)]
#[path = "output_guard_tests.rs"]
mod tests;
