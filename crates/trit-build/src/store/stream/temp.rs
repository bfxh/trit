use anyhow::{Context, Result, bail};
use std::fs::{self, File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

static TEMP_SEQ: AtomicU64 = AtomicU64::new(0);

/// 检查并创建临时文件：`create_new` 不跟随预置链接，冲突时换下一个唯一名。
pub(super) fn create_temp(path: &Path, noun: &str) -> Result<(PathBuf, File)> {
    trit_fsguard::reject_output(path, noun).map_err(anyhow::Error::msg)?;
    let parent = path.parent().context("路径没有父目录")?;
    trit_fsguard::dir::ensure_dir(parent, "输出目录").map_err(anyhow::Error::msg)?;
    let name = path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("artifact");
    for _ in 0..32 {
        let seq = TEMP_SEQ.fetch_add(1, Ordering::AcqRel);
        let candidate = parent.join(format!(".{name}.{}.{}.tmp", std::process::id(), seq));
        match OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&candidate)
        {
            Ok(file) => return Ok((candidate, file)),
            Err(error) if error.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(error) => {
                return Err(error)
                    .with_context(|| format!("创建临时文件 {} 失败", candidate.display()));
            }
        }
    }
    bail!("无法创建唯一临时文件：{}", path.display())
}

/// 写入 `bytes` 后原子替换目标；失败清掉临时文件。
pub(super) fn write_temp_file(path: &Path, bytes: &[u8], noun: &str) -> Result<()> {
    let (tmp, mut file) = create_temp(path, noun)?;
    if let Err(error) = file
        .write_all(bytes)
        .with_context(|| format!("写临时文件 {} 失败", tmp.display()))
    {
        drop(file);
        let _ = fs::remove_file(&tmp);
        return Err(error);
    }
    drop(file);
    super::replace_temp(&tmp, path)
}
