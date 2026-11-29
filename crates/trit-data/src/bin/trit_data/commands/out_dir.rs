//! 输出目录闸门：目录本身是符号链接时直接拒绝，再创建目录。

use std::path::Path;

use super::die;

pub(crate) fn ensure_out_dir(path: &Path) {
    if std::fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        die(&format!("{}: 输出目录是符号链接", path.display()));
    }
    std::fs::create_dir_all(path).unwrap_or_else(|e| die(&format!("建不了 {}: {e}", path.display())));
}
