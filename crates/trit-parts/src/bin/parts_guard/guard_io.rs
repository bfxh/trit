//! 状态/登记文件的安全落盘闸门：拒绝符号链接与非普通文件。

use std::path::Path;

pub(crate) fn reject_symlink(path: &Path) -> Result<(), String> {
    trit_fsguard::reject_output(path, "guard 输出")
}
