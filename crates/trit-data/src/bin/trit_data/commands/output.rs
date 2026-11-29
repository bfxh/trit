//! 输出文件闸门：目标本身是符号链接时拒绝写入。

use std::path::Path;

use super::die;

pub(crate) fn reject_output(path: &Path) {
    if std::fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink()) {
        die(&format!("{}: 输出是符号链接", path.display()));
    }
}
