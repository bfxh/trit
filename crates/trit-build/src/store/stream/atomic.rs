//! 同目录临时文件 + rename 的原子落盘；校验前置由调用方保证。

use anyhow::{Context, Error, Result};
use std::{fs, path::Path};

use super::{replace_temp, temp_path};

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
