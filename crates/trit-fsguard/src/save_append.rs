//! `save::append`：保留旧内容后整文件原子替换，不再以 append 句柄直接打开目标。

use std::fs;
use std::io;
use std::path::Path;

/// 拒绝链接/非普通文件后追加写入（保留既有内容）。`noun` 用于错误信息。
pub fn append(path: &Path, body: impl AsRef<[u8]>, noun: &str) -> Result<(), String> {
    crate::reject_output(path, noun)?;
    let mut combined = match fs::read(path) {
        Ok(bytes) => bytes,
        Err(error) if error.kind() == io::ErrorKind::NotFound => Vec::new(),
        Err(error) => return Err(format!("{}: {error}", path.display())),
    };
    combined.extend_from_slice(body.as_ref());
    super::write(path, combined, noun)
}
