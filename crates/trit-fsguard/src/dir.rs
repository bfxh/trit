//! 输出目录闸门（#998）：创建目录前拒绝符号链接祖先。
//!
//! `create_dir_all` 会跟随祖先链接，把整棵新目录建到包外。这里从目标向上
//! 找到最近的已存在目录：相对路径逐级检查到空路径，绝对路径检查到第一个
//! 已存在目录为止（避免把 macOS 的 `/var`、`/tmp` 系统链接当成攻击面）。

use std::fs;
use std::io;
use std::path::Path;

/// 创建输出目录；已存在则必须是真实目录，且有链接祖先时拒绝。
pub fn ensure_dir(path: &Path, noun: &str) -> Result<(), String> {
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
    fs::create_dir_all(path).map_err(|error| format!("{}: {error}", path.display()))
}

#[cfg(test)]
mod tests {
    use super::ensure_dir;
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("trit-fsguard-dir-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn nested_directories_are_created() {
        let dir = scratch("nested");
        let out = dir.join("a").join("b");
        ensure_dir(&out, "输出目录").unwrap();
        assert!(out.is_dir());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn file_target_is_rejected() {
        let dir = scratch("file");
        let file = dir.join("plain.bin");
        std::fs::write(&file, b"x").unwrap();
        assert!(ensure_dir(&file, "输出目录").is_err());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn symlink_ancestor_is_rejected_without_creating_target() {
        let dir = scratch("symlink");
        let outside = dir.join("outside");
        std::fs::create_dir_all(&outside).unwrap();
        let link = dir.join("link");
        std::os::unix::fs::symlink(&outside, &link).unwrap();

        let out = link.join("sub");
        assert!(ensure_dir(&out, "输出目录").is_err());
        assert!(!outside.join("sub").exists());
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
