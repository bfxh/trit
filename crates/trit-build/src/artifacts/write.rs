//! 产物落盘：整块写、流式写与 manifest 元数据。

use crate::store::ArtifactStore;
use anyhow::{Result, bail};
use serde_json::{Value, json};
use std::fs;
use std::io;
use std::path::Path;

pub(crate) fn write_artifact(store: &ArtifactStore, path: &Path, bytes: &[u8]) -> Result<String> {
    reject_symlink(path)?;
    store.put_and_write(bytes, path)
}

/// 流式生成产物：闭包写临时文件，缓存 blob 从临时文件生成，内存不持有整份文本。
pub(crate) fn write_stream_artifact<F>(
    store: &ArtifactStore,
    path: &Path,
    emit: F,
) -> Result<(String, u64)>
where
    F: FnOnce(&mut dyn io::Write) -> io::Result<()>,
{
    reject_symlink(path)?;
    store.put_stream_and_write(path, emit)
}

fn reject_symlink(path: &Path) -> Result<()> {
    if fs::symlink_metadata(path).is_ok_and(|metadata| metadata.file_type().is_symlink()) {
        bail!("{} 是符号链接，拒绝写入产物", path.display());
    }
    Ok(())
}

/// manifest 里的单个产物元数据；`stored` 是 blob 实际占用（压缩后）字节。
pub(crate) fn output_json(store: &ArtifactStore, bytes: &[u8], hash: &str) -> Value {
    output_json_len(store, bytes.len() as u64, hash)
}

pub(crate) fn output_json_len(store: &ArtifactStore, bytes: u64, hash: &str) -> Value {
    let stored = store.stored_len(hash).unwrap_or(bytes);
    json!({"bytes": bytes, "hash": hash, "stored": stored})
}
