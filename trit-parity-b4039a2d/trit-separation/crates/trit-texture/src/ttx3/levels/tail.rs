//! TTX3 文件尾与末级区尾对账（#720）。

use crate::TextureError;

/// 声明链自洽但文件比编码布局更长时拒绝尾部残留。
pub(super) fn check(
    bytes_len: usize,
    expected: u64,
    level_count: usize,
) -> Result<(), TextureError> {
    if expected < bytes_len as u64 {
        return Err(TextureError::Ttx3Level {
            level: level_count,
            message: format!(
                "文件尾 {bytes_len} 超过末级区尾 {expected}，残留 {} 字节",
                bytes_len as u64 - expected
            ),
        });
    }
    Ok(())
}
