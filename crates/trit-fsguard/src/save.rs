//! 过闸后写文件：`reject_output` + 整文件原子写入，错误串与各调用点原来的
//! `"{path}: {e}"` 一致，便于把裸 `fs::write` 逐行换掉而不改调用方的错误处理。
//!
//! `write` 不再直接打开目标路径，而是先写同目录下 `create_new` 独占的临时文件，
//! 再原子改名覆盖目标。这样即使检查与写入之间目标被替换成符号链接/硬链接，
//! 也不会写穿到受害者 inode（改名只替换目录项本身）。

use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

static NEXT_TEMP: AtomicU64 = AtomicU64::new(0);
fn temp_sibling(path: &Path) -> PathBuf {
    let seq = NEXT_TEMP.fetch_add(1, Ordering::Relaxed);
    let pid = std::process::id();
    let name = path
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_else(|| "out".to_string());
    path.with_file_name(format!(".{name}.{pid}.{seq}.trit-tmp"))
}

/// 拒绝链接/非普通文件后整文件写入（覆盖而非追加）。`noun` 用于错误信息。
pub fn write(path: &Path, body: impl AsRef<[u8]>, noun: &str) -> Result<(), String> {
    super::reject_output(path, noun)?;
    let body = body.as_ref();
    let mut last_error = None;
    for _ in 0..32 {
        let tmp = temp_sibling(path);
        match OpenOptions::new().write(true).create_new(true).open(&tmp) {
            Ok(mut file) => {
                let outcome = (|| -> io::Result<()> {
                    file.write_all(body)?;
                    file.flush()?;
                    drop(file);
                    fs::rename(&tmp, path)
                })();
                if let Err(error) = outcome {
                    let _ = fs::remove_file(&tmp);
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
        last_error.map(|e| e.kind())
    ))
}

/// 拒绝链接/非普通文件后追加写入（保留既有内容）。`noun` 用于错误信息。
pub fn append(path: &Path, body: impl AsRef<[u8]>, noun: &str) -> Result<(), String> {
    super::reject_output(path, noun)?;
    let mut file = OpenOptions::new()
        .create(true)
        .append(true)
        .open(path)
        .map_err(|e| format!("{}: {e}", path.display()))?;
    file.write_all(body.as_ref())
        .map_err(|e| format!("{}: {e}", path.display()))
}
