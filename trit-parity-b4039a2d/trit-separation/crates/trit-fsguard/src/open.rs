//! 链接安全的长生命周期句柄：打开后复核目标类型、硬链接数与路径身份，
//! 让追加/锁文件在检查与打开之间被换成符号链接或硬链接时也不会写穿受害者。

use std::fs::{self, File, OpenOptions};
use std::io;
use std::path::Path;

fn mapped(path: &Path, error: io::Error) -> String {
    format!("{}: {error}", path.display())
}

#[cfg(unix)]
fn handle_links(file: &File) -> io::Result<u64> {
    use std::os::unix::fs::MetadataExt as _;
    Ok(file.metadata()?.nlink())
}

#[cfg(unix)]
fn same_identity(file: &File, path: &Path) -> io::Result<bool> {
    use std::os::unix::fs::MetadataExt as _;
    let handle = file.metadata()?;
    let path_meta = fs::symlink_metadata(path)?;
    Ok(handle.dev() == path_meta.dev() && handle.ino() == path_meta.ino())
}

#[cfg(windows)]
fn handle_info(file: &File) -> io::Result<(u32, u64, u32)> {
    use std::os::windows::io::AsRawHandle as _;
    use windows_sys::Win32::Storage::FileSystem::{
        BY_HANDLE_FILE_INFORMATION, GetFileInformationByHandle,
    };
    // SAFETY: 全零是 BY_HANDLE_FILE_INFORMATION 的合法初始值；句柄来自存活的 File。
    let mut info: BY_HANDLE_FILE_INFORMATION = unsafe { std::mem::zeroed() };
    // SAFETY: 句柄有效，info 是可写输出参数；返回 0 时读 last_os_error。
    let ok = unsafe { GetFileInformationByHandle(file.as_raw_handle(), &mut info) };
    if ok == 0 {
        return Err(io::Error::last_os_error());
    }
    let index = (u64::from(info.nFileIndexHigh) << 32) | u64::from(info.nFileIndexLow);
    Ok((info.dwVolumeSerialNumber, index, info.nNumberOfLinks))
}

#[cfg(windows)]
fn handle_links(file: &File) -> io::Result<u64> {
    Ok(u64::from(handle_info(file)?.2))
}

#[cfg(windows)]
fn same_identity(file: &File, path: &Path) -> io::Result<bool> {
    // 用 OPEN_REPARSE_POINT 重新打开目录项本身（不跟随符号链接），对比文件身份。
    use std::os::windows::fs::OpenOptionsExt as _;
    const OPEN_REPARSE_POINT: u32 = 0x0020_0000;
    let (volume, index, _) = handle_info(file)?;
    let path_file = OpenOptions::new()
        .read(true)
        .custom_flags(OPEN_REPARSE_POINT)
        .open(path)?;
    let (path_volume, path_index, _) = handle_info(&path_file)?;
    Ok(volume == path_volume && index == path_index)
}

#[cfg(not(any(unix, windows)))]
fn handle_links(_file: &File) -> io::Result<u64> {
    Err(io::Error::new(
        io::ErrorKind::Unsupported,
        "当前平台不支持硬链接计数",
    ))
}

#[cfg(not(any(unix, windows)))]
fn same_identity(_file: &File, _path: &Path) -> io::Result<bool> {
    Err(io::Error::new(
        io::ErrorKind::Unsupported,
        "当前平台不支持文件身份复核",
    ))
}

fn validate(file: &File, path: &Path, noun: &str) -> Result<(), String> {
    let meta = file.metadata().map_err(|error| mapped(path, error))?;
    if !meta.is_file() {
        return Err(format!("{}: {noun}不是普通文件，拒绝写入", path.display()));
    }
    let links = handle_links(file).map_err(|error| mapped(path, error))?;
    if links > 1 {
        return Err(format!(
            "{}: {noun}是硬链接（同一文件有多个目录项），拒绝写入",
            path.display()
        ));
    }
    let path_meta = fs::symlink_metadata(path).map_err(|error| mapped(path, error))?;
    if path_meta.file_type().is_symlink() {
        return Err(format!("{}: {noun}是符号链接，拒绝写入", path.display()));
    }
    if !path_meta.is_file() {
        return Err(format!("{}: {noun}已存在且不是普通文件", path.display()));
    }
    if !same_identity(file, path).map_err(|error| mapped(path, error))? {
        return Err(format!(
            "{}: {noun}在打开期间被替换，拒绝写入",
            path.display()
        ));
    }
    super::dir::check_dir(path.parent().unwrap_or(Path::new("")), "输出目录")?;
    Ok(())
}

fn open_validated(
    path: &Path,
    noun: &str,
    configure: impl FnOnce(&mut OpenOptions),
) -> Result<File, String> {
    super::reject_output(path, noun)?;
    let mut options = OpenOptions::new();
    configure(&mut options);
    let file = options.open(path).map_err(|error| mapped(path, error))?;
    validate(&file, path, noun)?;
    Ok(file)
}

/// 链接安全地打开追加句柄（不存在则创建，不截断既有内容）。
pub fn append(path: &Path, noun: &str) -> Result<File, String> {
    open_validated(path, noun, |options| {
        options.create(true).append(true);
    })
}

/// 链接安全地打开读写句柄（不存在则创建，绝不截断；调用方须先持锁再改内容）。
pub fn update(path: &Path, noun: &str) -> Result<File, String> {
    open_validated(path, noun, |options| {
        options.read(true).write(true).create(true).truncate(false);
    })
}

#[cfg(test)]
mod tests {
    use super::{append, update};
    use std::path::PathBuf;

    fn scratch(tag: &str) -> PathBuf {
        let dir =
            std::env::temp_dir().join(format!("trit-fsguard-open-{}-{tag}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn append_and_update_preserve_existing_content() {
        let dir = scratch("normal");
        let path = dir.join("log.txt");
        let mut file = append(&path, "日志").expect("创建追加句柄");
        std::io::Write::write_all(&mut file, b"a").unwrap();
        drop(file);
        let mut file = append(&path, "日志").expect("再次打开追加句柄");
        std::io::Write::write_all(&mut file, b"b").unwrap();
        drop(file);
        assert_eq!(std::fs::read(&path).unwrap(), b"ab");

        let file = update(&path, "锁").expect("打开读写句柄");
        drop(file);
        assert_eq!(std::fs::read(&path).unwrap(), b"ab");
        let missing = dir.join("fresh.lock");
        drop(update(&missing, "锁").expect("创建新文件"));
        assert!(missing.is_file());
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn hardlink_target_is_rejected_without_touching_victim() {
        let dir = scratch("hardlink");
        let victim = dir.join("victim.txt");
        let out = dir.join("out.txt");
        crate::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
        std::fs::hard_link(&victim, &out).unwrap();
        assert!(append(&out, "日志").is_err());
        assert!(update(&out, "锁").is_err());
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[cfg(unix)]
    #[test]
    fn symlink_target_is_rejected_without_touching_victim() {
        let dir = scratch("symlink");
        let victim = dir.join("victim.txt");
        let out = dir.join("out.txt");
        crate::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
        std::os::unix::fs::symlink(&victim, &out).unwrap();
        assert!(append(&out, "日志").is_err());
        assert!(update(&out, "锁").is_err());
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
