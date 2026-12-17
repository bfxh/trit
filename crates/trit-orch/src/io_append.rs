//! 安全追加：拒绝链接目标后读旧内容 + 新内容原子替换，返回旧内容供回滚。

use std::fs;
use std::io;
use std::path::Path;

use super::io_secure::write_synced;

/// 拒绝链接/非普通文件后原子追加，返回追加前的原内容供 sidecar 失败时回滚。
pub(crate) fn append_synced(path: &Path, body: &[u8], noun: &str) -> Result<Vec<u8>, String> {
    trit_fsguard::reject_output(path, noun)?;
    let previous = match fs::read(path) {
        Ok(bytes) => bytes,
        Err(error) if error.kind() == io::ErrorKind::NotFound => Vec::new(),
        Err(error) => return Err(format!("{}: {error}", path.display())),
    };
    let mut merged = Vec::with_capacity(previous.len().saturating_add(body.len()));
    merged.extend_from_slice(&previous);
    merged.extend_from_slice(body);
    write_synced(path, &merged, noun)?;
    Ok(previous)
}
