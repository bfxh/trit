//! 输出路径安全闸门（#844/#851/#878/#880/#999 共用）：
//! 拒绝符号链接、非普通文件与硬链接，避免 `fs::write` 写穿到包外 inode。

use std::path::Path;

/// 目标已存在且不是「单链接普通文件」时拒绝；不存在则放行。
pub fn reject_symlink(path: &Path) -> Result<(), String> {
    trit_fsguard::reject_output(path, "输出")
}
