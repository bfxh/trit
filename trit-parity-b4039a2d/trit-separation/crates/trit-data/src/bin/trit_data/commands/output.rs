//! 输出文件闸门：拒绝符号链接、非普通文件与硬链接（#999）。

use std::path::Path;

use super::die;

pub(crate) fn reject_output(path: &Path) {
    if let Err(message) = trit_fsguard::reject_output(path, "输出") {
        die(&message);
    }
}
