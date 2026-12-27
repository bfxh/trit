//! WSP3 RLE 解压的绝对长度护栏：与 `from_wsp3` / `huffman_decode` 共用 256 MiB 上限。

use crate::error::{Error, Result};
use crate::wsp3::MAX_RAW_BYTES;

/// 校验声明长度并只为受上限约束的输出预留容量。
pub(super) fn output(expected: usize, input_len: usize) -> Result<Vec<u8>> {
    if expected > MAX_RAW_BYTES {
        return Err(Error::Wire(format!(
            "WSP3 解包声明长度 {expected} 超过上限 {MAX_RAW_BYTES}"
        )));
    }
    Ok(Vec::with_capacity(
        expected.min(input_len.saturating_mul(130)),
    ))
}
