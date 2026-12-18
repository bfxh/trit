//! 落盘安全原语：拒绝链接目标 + 唯一临时文件 `create_new` + `sync_data` + 原子替换。

use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

pub(crate) static NEXT_TEMP: AtomicU64 = AtomicU64::new(0);

fn temp_sibling(path: &Path) -> PathBuf {
    let seq = NEXT_TEMP.fetch_add(1, Ordering::AcqRel);
    let pid = std::process::id();
    let name = path
        .file_name()
        .map(|name| name.to_string_lossy().into_owned())
        .unwrap_or_else(|| "out".to_string());
    path.with_file_name(format!(".{name}.{pid}.{seq}.trit-tmp"))
}

/// 拒绝链接/非普通文件后整文件原子写入并 `sync_data`。
pub(crate) fn write_synced(path: &Path, body: &[u8], noun: &str) -> Result<(), String> {
    trit_fsguard::reject_output(path, noun)?;
    let mut last_error = None;
    for _ in 0..32 {
        let temporary = temp_sibling(path);
        match OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&temporary)
        {
            Ok(mut file) => {
                let outcome = (|| -> io::Result<()> {
                    file.write_all(body)?;
                    file.sync_data()?;
                    drop(file);
                    super::replace_file(&temporary, path)
                })();
                if let Err(error) = outcome {
                    let _ = fs::remove_file(&temporary);
                    return Err(format!("{}: {error}", path.display()));
                }
                return Ok(());
            }
            Err(error) if error.kind() == io::ErrorKind::AlreadyExists => {
                last_error = Some(error);
            }
            Err(error) => return Err(format!("{}: {error}", path.display())),
        }
    }
    Err(format!(
        "{}: 无法创建唯一临时文件（{:?}）",
        path.display(),
        last_error.map(|error| error.kind())
    ))
}

/// 拒绝符号链接、硬链接与非普通文件目标（含链接祖先目录）。
pub(crate) fn reject(path: &Path, noun: &str) -> Result<(), String> {
    trit_fsguard::reject_output(path, noun)
}

/// 按闸门创建父目录；祖先为链接/非目录时拒绝。
pub(crate) fn ensure_parent(path: &Path, noun: &str) -> Result<(), String> {
    if let Some(parent) = path.parent()
        && !parent.as_os_str().is_empty()
    {
        trit_fsguard::dir::ensure_dir(parent, noun)?;
    }
    Ok(())
}

pub(crate) fn trace_write(path: &Path, body: &[u8], noun: &str) -> Result<(), crate::Error> {
    write_synced(path, body, noun).map_err(|message| crate::Error::TraceIo {
        path: path.display().to_string(),
        message,
    })
}

pub(crate) fn trace_reject(path: &Path, noun: &str) -> Result<(), crate::Error> {
    reject(path, noun).map_err(|message| crate::Error::TraceIo {
        path: path.display().to_string(),
        message,
    })
}
