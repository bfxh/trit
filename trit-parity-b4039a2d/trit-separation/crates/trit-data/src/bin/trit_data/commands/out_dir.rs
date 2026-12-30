//! 输出目录闸门：目录本身或祖先目录是符号链接时直接拒绝，再创建目录。

use std::path::Path;

use super::die;

pub(crate) fn ensure_out_dir(path: &Path) {
    if let Err(e) = trit_fsguard::dir::check_dir(path, "输出目录") {
        die(&e);
    }
    std::fs::create_dir_all(path).unwrap_or_else(|e| die(&format!("建不了 {}: {e}", path.display())));
}
