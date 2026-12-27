//! WSPM 条目校验：entry.method / blob 格式一致性。

use crate::error::{Error, Result};

/// `entry.method` 与 blob 首部魔数不符时拒绝（0=WSP2、1=WSP3、2=WSP4）。
/// 未知魔数留给 `decode_auto` 报原有的解码错误。
pub(super) fn blob_method(blob: &[u8], method: u8, name: &str) -> Result<()> {
    let actual = if blob.starts_with(b"WSP2") {
        Some(0u8)
    } else if blob.starts_with(b"WSP3") {
        Some(1u8)
    } else if blob.starts_with(b"WSP4") {
        Some(2u8)
    } else {
        None
    };
    match actual {
        Some(actual) if actual != method => Err(Error::Wire(format!(
            "`{name}` 的 method {method} 与 blob 格式 {actual} 不符"
        ))),
        _ => Ok(()),
    }
}
