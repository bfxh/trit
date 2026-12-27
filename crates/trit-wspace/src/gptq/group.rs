//! 分组量化与低秩残差共用的列块大小校验。
use crate::error::{Error, Result};
#[rustfmt::skip] pub(crate) fn checked_group(group: usize, cols: usize) -> Result<usize> { if group == 0 { return Err(Error::InvalidBlock { block: 0 }); } Ok(group.min(cols)) }
