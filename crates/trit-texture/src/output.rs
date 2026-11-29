//! 输出路径安全闸门（#844/#851/#878/#880 共用）：拒绝把产物写进符号链接。

use std::path::Path;

/// 目标已存在且是符号链接时拒绝；不存在则放行（调用方随后创建普通文件）。
pub fn reject_symlink(path: &Path) -> Result<(), String> {
    match std::fs::symlink_metadata(path) {
        Ok(metadata) if metadata.file_type().is_symlink() => {
            Err(format!("{} 是符号链接，拒绝写入", path.display()))
        }
        Ok(_) => Ok(()),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(()),
        Err(error) => Err(format!("{}: {error}", path.display())),
    }
}
