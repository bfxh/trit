//! WSPM `bias_ref` 形状契约：目标必须是长度等于源行数的 vector 张量。

use super::entry::ModelEntry;
use crate::error::{Error, Result};

pub(super) fn check(entries: &[ModelEntry], index: usize) -> Result<()> {
    let Some(source) = entries.get(index) else {
        return Ok(());
    };
    let Some(target) = source.bias else {
        return Ok(());
    };
    let bias = entries
        .get(target)
        .ok_or_else(|| Error::Wire(format!("`{}` 的 bias 引用 {target} 越界", source.name)))?;
    if !bias.vector || bias.cols != source.rows {
        return Err(Error::Wire(format!(
            "`{}` 的 bias 引用 `{}` 不是长度 {} 的 vector 张量",
            source.name, bias.name, source.rows
        )));
    }
    Ok(())
}

pub(super) fn check_all(entries: &[ModelEntry]) -> Result<()> {
    for index in 0..entries.len() {
        check(entries, index)?;
    }
    Ok(())
}
