//! 流式产物写盘：安全临时文件 + 边写边哈希，缓存 blob 从临时文件压缩或复制。

use super::ArtifactStore;
use anyhow::{Context, Result, anyhow, bail};
use flate2::GzBuilder;
use std::fs::{self, File};
use std::io::{self, BufWriter, Write};
use std::path::Path;
use std::time::Duration;

#[path = "stream_hash.rs"]
mod hashing;
#[path = "stream/temp.rs"]
mod temp;
use hashing::HashingWriter;

/// 大产物用快速 gzip 档：12 变量 `truth.csv` 约 19.5 MB，默认档压缩耗时
/// 比快速档多约 3.8 倍，而体积只小约 25%。阈值以下的文本仍用默认档。
const FAST_GZIP_BYTES: u64 = 4 * 1024 * 1024;

impl ArtifactStore {
    /// 流式生成一份产物并落盘：写入临时文件时同步算哈希，缓存 blob 从临时文件
    /// 压缩/复制，最后原子替换目标；峰值只保留 `BufWriter` 与压缩器的小缓冲。
    pub(crate) fn put_stream_and_write<F>(&self, dest: &Path, emit: F) -> Result<(String, u64)>
    where
        F: FnOnce(&mut dyn Write) -> io::Result<()>,
    {
        let (tmp, file) = temp::create_temp(dest, "输出")?;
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
        trit_fsguard::dir::ensure_dir(root, "blob 目录").map_err(anyhow::Error::msg)?;
        let raw_len = fs::metadata(source)
            .with_context(|| format!("读临时产物元数据 {} 失败", source.display()))?
            .len();
        let gz_target = root.join(format!("{hash}.gz"));
        let (gz_tmp, output) = temp::create_temp(&gz_target, "输出")?;
        let gz_len = {
            let mut input = File::open(source)
                .with_context(|| format!("读临时产物 {} 失败", source.display()))?;
            let mut encoder = GzBuilder::new().mtime(0).write(
                output,
                if raw_len >= FAST_GZIP_BYTES {
                    flate2::Compression::fast()
                } else {
                    flate2::Compression::default()
                },
            );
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
        let (raw_tmp, mut output) = temp::create_temp(&raw_target, "输出")?;
        let mut input =
            File::open(source).with_context(|| format!("读临时产物 {} 失败", source.display()))?;
        if let Err(error) = io::copy(&mut input, &mut output).context("复制 blob 失败") {
            let _ = fs::remove_file(&raw_tmp);
            return Err(error);
        }
        drop(output);
        replace_temp(&raw_tmp, &raw_target)
    }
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

mod atomic;

pub(crate) use atomic::write_atomic;

#[cfg(test)]
#[path = "stream/temp_tests.rs"]
mod temp_tests;
