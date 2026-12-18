//! 输出目录闸门（#998/#996/#988）：写入前拒绝符号链接祖先。
//! 绝对路径跳过 macOS 的 `/var`、`/tmp` 系统链接，其余逐级检查到根。
use std::fs;
use std::io;
use std::path::{Component, Path, PathBuf};

fn system_link(part: &Path) -> bool {
    cfg!(unix) && matches!(part.to_str(), Some("/var" | "/tmp"))
}

/// 只检查目录及其祖先，不创建任何东西；按路径组件逐级检查，避免尾部 `/` 或 `/.` 解引用链接。
pub fn check_dir(path: &Path, noun: &str) -> Result<(), String> {
    let mut prefix = PathBuf::new();
    for component in path.components() {
        prefix.push(component.as_os_str());
        if matches!(component, Component::Prefix(_)) {
            continue;
        }
        match fs::symlink_metadata(&prefix) {
            Ok(m) if m.file_type().is_symlink() && !system_link(&prefix) => {
                return Err(format!(
                    "{}: {noun}的祖先目录是符号链接，拒绝写入",
                    prefix.display()
                ));
            }
            Ok(m) if !m.file_type().is_symlink() && !m.is_dir() => {
                return Err(format!("{}: {noun}的祖先不是目录", prefix.display()));
            }
            Ok(_) => {}
            Err(error) if error.kind() == io::ErrorKind::NotFound => {}
            Err(error) => return Err(format!("{}: {error}", prefix.display())),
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
