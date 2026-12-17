//! 渲染输出的安全落盘闸门：拒绝符号链接、非普通文件与硬链接（#999）。
use std::path::Path;

#[allow(dead_code)]
pub(crate) fn reject_symlink(path: &Path) -> Result<(), String> {
    trit_fsguard::dir::check_dir(path.parent().unwrap_or(Path::new("")), "输出目录")?;
    trit_fsguard::reject_output(path, "输出")
}
#[cfg(test)]
#[path = "guard_hardlink_tests.rs"]
mod hardlink_tests;
#[cfg(test)]
#[path = "guard_tests.rs"]
mod tests;
