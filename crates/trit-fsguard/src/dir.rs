//! 输出目录闸门（#998/#996）：写入前拒绝符号链接祖先。
//!
//! `create_dir_all` / `fs::write` 会跟随祖先链接，把文件写到包外。这里从目标
//! 向上找到最近的已存在目录：相对路径逐级检查到空路径，绝对路径检查到第一个
//! 已存在目录为止（避免把 macOS 的 `/var`、`/tmp` 系统链接当成攻击面）。

use std::fs;
use std::io;
use std::path::Path;

/// 只检查目录及其祖先，不创建任何东西；目标不存在时向上查最近已存在目录。
pub fn check_dir(path: &Path, noun: &str) -> Result<(), String> {
    if path.as_os_str().is_empty() {
        return Ok(());
    }
    let absolute = path.is_absolute();
    let mut current = Some(path);
    while let Some(part) = current {
        match fs::symlink_metadata(part) {
            Ok(metadata) if metadata.file_type().is_symlink() => {
                return Err(format!(
                    "{}: {noun}的祖先目录是符号链接，拒绝写入",
                    part.display()
                ));
            }
            Ok(metadata) if !metadata.is_dir() => {
                return Err(format!("{}: {noun}的祖先不是目录", part.display()));
            }
            Ok(_) if absolute => break,
            Ok(_) => current = part.parent(),
            Err(error) if error.kind() == io::ErrorKind::NotFound => current = part.parent(),
            Err(error) => return Err(format!("{}: {error}", part.display())),
        }
    }
    Ok(())
}

/// 创建输出目录；已存在则必须是真实目录，且有链接祖先时拒绝。
pub fn ensure_dir(path: &Path, noun: &str) -> Result<(), String> {
    check_dir(path, noun)?;
    fs::create_dir_all(path).map_err(|error| format!("{}: {error}", path.display()))
}

#[cfg(test)]
#[path = "dir_tests.rs"]
mod tests;
