//! 流式产物写盘：临时文件 + 边写边哈希，缓存 blob 从临时文件压缩或复制。

use super::ArtifactStore;
use anyhow::{Context, Error, Result, anyhow, bail};
use flate2::GzBuilder;
use std::fs::{self, File};
use std::io::{self, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

#[path = "stream_hash.rs"]
mod hashing;
use hashing::HashingWriter;
static TEMP_SEQ: AtomicU64 = AtomicU64::new(0);

impl ArtifactStore {
    /// 流式生成一份产物并落盘：写入临时文件时同步算哈希，缓存 blob 从临时文件
    /// 压缩/复制，最后原子替换目标；峰值只保留 `BufWriter` 与压缩器的小缓冲。
    pub(crate) fn put_stream_and_write<F>(&self, dest: &Path, emit: F) -> Result<(String, u64)>
    where
        F: FnOnce(&mut dyn Write) -> io::Result<()>,
    {
        let tmp = temp_path(dest)?;
        let file =
            File::create(&tmp).with_context(|| format!("创建临时产物 {} 失败", tmp.display()))?;
        let mut writer = HashingWriter::new(BufWriter::new(file));
        if let Err(error) = emit(&mut writer) {
            let _ = fs::remove_file(&tmp);
            return Err(error).with_context(|| format!("生成流式产物 {} 失败", dest.display()));
        }
        writer.flush().context("刷新流式产物失败")?;
        let (buffer, hasher, bytes) = writer.into_parts();
        let file = buffer
            .into_inner()
            .map_err(|error| anyhow!("结束流式产物失败：{}", error.error()))?;
        drop(file);
        let hash = crate::hex(hasher.finish());
        if let Err(error) = self.cache_file(&tmp, &hash) {
            let _ = fs::remove_file(&tmp);
            return Err(error);
        }
        replace_temp(&tmp, dest)?;
        Ok((hash, bytes))
    }

    /// 从已写好的临时文件生成缓存 blob；压缩不划算时存 raw。
    fn cache_file(&self, source: &Path, hash: &str) -> Result<()> {
        let Some(root) = self.blob_root() else {
            return Ok(());
        };
        if self.blob_path(hash).is_some() {
            return Ok(());
        }
        fs::create_dir_all(root)
            .with_context(|| format!("创建 blob 目录 {} 失败", root.display()))?;
        let raw_len = fs::metadata(source)
            .with_context(|| format!("读临时产物元数据 {} 失败", source.display()))?
            .len();
        let gz_target = root.join(format!("{hash}.gz"));
        let gz_tmp = temp_path(&gz_target)?;
        let gz_len = {
            let mut input = File::open(source)
                .with_context(|| format!("读临时产物 {} 失败", source.display()))?;
            let output = File::create(&gz_tmp)
                .with_context(|| format!("创建临时 blob {} 失败", gz_tmp.display()))?;
            let mut encoder = GzBuilder::new()
                .mtime(0)
                .write(output, flate2::Compression::default());
            io::copy(&mut input, &mut encoder).context("流式 gzip 压缩失败")?;
            let output = encoder.finish().context("流式 gzip 收尾失败")?;
            output
                .metadata()
                .with_context(|| format!("读临时 blob 元数据 {} 失败", gz_tmp.display()))?
                .len()
        };
        if gz_len.saturating_add(16) < raw_len {
            return replace_temp(&gz_tmp, &gz_target);
        }
        let _ = fs::remove_file(&gz_tmp);
        let raw_target = root.join(hash);
        let raw_tmp = temp_path(&raw_target)?;
        fs::copy(source, &raw_tmp)
            .with_context(|| format!("复制 blob {} 失败", raw_tmp.display()))?;
        replace_temp(&raw_tmp, &raw_target)
    }
}

/// 同目录临时文件名；同名产物并发写时用进程号 + 序号区分。
fn temp_path(path: &Path) -> Result<PathBuf> {
    let parent = path.parent().context("路径没有父目录")?;
    fs::create_dir_all(parent).with_context(|| format!("创建目录 {} 失败", parent.display()))?;
    let name = path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("artifact");
    let seq = TEMP_SEQ.fetch_add(1, Ordering::SeqCst);
    Ok(parent.join(format!(".{name}.{}.{}.tmp", std::process::id(), seq)))
}

/// 临时文件原子替换目标。
///
/// `std::fs::rename` 在 Unix 是原子替换，在 Windows 是 `MoveFileExW` +
/// `MOVEFILE_REPLACE_EXISTING`，目标存在也能直接替换。**不要先删目标**：
/// 删除和 rename 之间的窗口会让读者看到文件消失，并发构建还会互删刚写好的产物。
/// Windows 唯一需要处理的是目标被别的进程占用（sharing violation），短暂重试；
/// 重试仍失败就 fail-closed，不退回“删了再写”。
fn replace_temp(tmp: &Path, dest: &Path) -> Result<()> {
    let mut attempts = 0usize;
    loop {
        match fs::rename(tmp, dest) {
            Ok(()) => return Ok(()),
            Err(error)
                if cfg!(windows)
                    && error.kind() == io::ErrorKind::PermissionDenied
                    && attempts < 20 =>
            {
                attempts += 1;
                std::thread::sleep(Duration::from_millis(10));
            }
            Err(error) => {
                let _ = fs::remove_file(tmp);
                bail!("替换 {} 失败：{error}", dest.display());
            }
        }
    }
}

/// 同目录临时文件 + rename。
pub(crate) fn write_atomic(path: &Path, bytes: &[u8]) -> Result<()> {
    trit_fsguard::reject_output(path, "输出").map_err(Error::msg)?;
    let tmp = temp_path(path)?;
    fs::write(&tmp, bytes).with_context(|| {
        let _ = fs::remove_file(&tmp);
        format!("写临时文件 {} 失败", tmp.display())
    })?;
    replace_temp(&tmp, path)
}
