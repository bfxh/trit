//! 输出目录闸门：目录本身或祖先目录是符号链接时直接拒绝，再创建目录。

use std::path::Path;

use super::die;

pub(crate) fn ensure_out_dir(path: &Path) {
    trit_fsguard::dir::ensure_dir(path, "输出目录").unwrap_or_else(|e| die(&e));
}
