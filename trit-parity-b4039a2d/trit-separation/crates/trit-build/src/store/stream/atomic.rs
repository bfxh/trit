//! 同目录临时文件 + rename 的原子落盘；校验与 `create_new` 在 `temp` 中。

use anyhow::Result;
use std::path::Path;

use super::temp;

pub(crate) fn write_atomic(path: &Path, bytes: &[u8]) -> Result<()> {
    temp::write_temp_file(path, bytes, "输出")
}
