//! 输出路径闸门（#998/#999）：拒绝符号链接、非普通文件和硬链接。硬链接共享 inode，
//! 只判 `is_symlink` 会让 `fs::write` 截断包外受害者；Unix 用 `nlink` 计数，
//! Windows 用 `GetFileInformationByHandle` 的 `nNumberOfLinks`。
#![deny(unsafe_op_in_unsafe_fn)]

use std::fs;
use std::io;
use std::path::Path;

pub mod dir;

/// 目标当前有多个目录项（硬链接）时返回 `true`；不存在返回 `false`。
pub fn has_multiple_links(path: &Path) -> io::Result<bool> {
    match link_count(path) {
        Ok(count) => Ok(count > 1),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(false),
        Err(error) => Err(error),
    }
}
/// 目标现有的硬链接数。目标不存在时返回 `NotFound`。
pub fn link_count(path: &Path) -> io::Result<u64> {
    #[cfg(unix)]
    {
        use std::os::unix::fs::MetadataExt as _;
        Ok(fs::metadata(path)?.nlink())
    }
    #[cfg(windows)]
    {
        use std::os::windows::io::AsRawHandle as _;
        use windows_sys::Win32::Storage::FileSystem::{
            BY_HANDLE_FILE_INFORMATION, GetFileInformationByHandle,
        };
        let file = fs::File::open(path)?;
        // SAFETY: 全零是 BY_HANDLE_FILE_INFORMATION 的合法初始值；句柄来自存活的 File。
        let mut info: BY_HANDLE_FILE_INFORMATION = unsafe { std::mem::zeroed() };
        // SAFETY: 句柄有效，info 是可写输出参数；返回 0 时读 last_os_error。
        let ok = unsafe { GetFileInformationByHandle(file.as_raw_handle(), &mut info) };
        if ok == 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(u64::from(info.nNumberOfLinks))
    }
    #[cfg(not(any(unix, windows)))]
    {
        let _ = path;
        Err(io::Error::new(
            io::ErrorKind::Unsupported,
            "当前平台不支持硬链接计数",
        ))
    }
}

/// 写输出前的统一闸门；`noun` 用于错误信息（如「输出」「输出目录」）。
pub fn reject_output(path: &Path, noun: &str) -> Result<(), String> {
    dir::check_dir(path.parent().unwrap_or(Path::new("")), "输出目录")?;
    match fs::symlink_metadata(path) {
        Ok(metadata) if metadata.file_type().is_symlink() => {
            Err(format!("{}: {noun}是符号链接，拒绝写入", path.display()))
        }
        Ok(metadata) if !metadata.is_file() => {
            Err(format!("{}: {noun}已存在且不是普通文件", path.display()))
        }
        Ok(_) => match has_multiple_links(path) {
            Ok(true) => Err(format!(
                "{}: {noun}是硬链接（同一文件有多个目录项），拒绝写入",
                path.display()
            )),
            Ok(false) => Ok(()),
            Err(error) => Err(format!("{}: {error}", path.display())),
        },
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(()),
        Err(error) => Err(format!("{}: {error}", path.display())),
    }
}
pub mod open;
pub mod save;

#[cfg(test)]
mod tests {
    use super::{has_multiple_links, link_count, reject_output};
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("trit-fsguard-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn hardlink_is_counted_and_rejected() {
        let dir = scratch("hardlink");
        let victim = dir.join("victim.glb");
        let out = dir.join("out.glb");
        std::fs::write(&victim, b"ORIGINAL").unwrap();
        std::fs::hard_link(&victim, &out).unwrap();

        assert_eq!(link_count(&out).unwrap(), 2);
        assert!(has_multiple_links(&out).unwrap());
        assert!(reject_output(&out, "输出").is_err());

        std::fs::write(&out, b"REPLACED").unwrap();
        assert_eq!(std::fs::read(&victim).unwrap(), b"REPLACED");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn regular_and_missing_paths_are_allowed() {
        let dir = scratch("plain");
        let regular = dir.join("plain.glb");
        std::fs::write(&regular, b"data").unwrap();

        assert_eq!(link_count(&regular).unwrap(), 1);
        assert!(!has_multiple_links(&regular).unwrap());
        assert!(reject_output(&regular, "输出").is_ok());
        assert!(reject_output(&dir.join("missing.glb"), "输出").is_ok());

        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn directory_target_is_rejected() {
        let dir = scratch("dir");
        assert!(reject_output(&dir, "输出").is_err());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn symlink_target_is_rejected() {
        let dir = scratch("symlink");
        let victim = dir.join("victim.glb");
        let out = dir.join("out.glb");
        std::fs::write(&victim, b"ORIGINAL").unwrap();
        std::os::unix::fs::symlink(&victim, &out).unwrap();

        assert!(reject_output(&out, "输出").is_err());
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
