//! TTX3 级链与编码布局对账：尺寸链、目录偏移与文件尾（#720）。
//!
//! 级目录紧接头部，每级瓦片目录与载荷按 `level_storage_bytes` 连续排布；
//! 尺寸非法走 `Ttx3Dims`，级链/目录/尾部走 `Ttx3Level`，截断留给 `layout`。
use super::{ArchiveLevel, HEADER_BYTES, LEVEL_ENTRY_BYTES, level_storage_bytes, validate_dims};
use crate::TextureError;
mod tail;
/// 校验级尺寸链与目录偏移（越界偏移留给 `layout` 报截断）。
pub(super) fn validate_chain(
    bytes_len: usize,
    levels: &[ArchiveLevel],
) -> Result<u64, TextureError> {
    let mut expected = HEADER_BYTES as u64 + levels.len() as u64 * LEVEL_ENTRY_BYTES as u64;
    for (index, entry) in levels.iter().enumerate() {
        validate_dims(entry.width, entry.height)?;
        if index > 0 {
            let previous = &levels[index - 1];
            if entry.width > previous.width || entry.height > previous.height {
                return Err(TextureError::Ttx3Level {
                    level: index,
                    message: format!(
                        "级尺寸 {}×{} 不得大于上一级 {}×{}",
                        entry.width, entry.height, previous.width, previous.height
                    ),
                });
            }
            if entry.width == previous.width && entry.height == previous.height {
                return Err(TextureError::Ttx3Level {
                    level: index,
                    message: "相邻级尺寸完全相同".into(),
                });
            }
        }
        if entry.dir_offset != expected && entry.dir_offset < bytes_len as u64 {
            return Err(TextureError::Ttx3Level {
                level: index,
                message: format!(
                    "瓦片目录偏移 {} 与编码布局 {} 不符（级数谎报或目录被改写）",
                    entry.dir_offset, expected
                ),
            });
        }
        expected =
            expected.saturating_add(level_storage_bytes(entry.width, entry.height, entry.policy));
    }
    Ok(expected)
}

pub(super) fn validate_tail(
    bytes_len: usize,
    expected: u64,
    level_count: usize,
) -> Result<(), TextureError> {
    tail::check(bytes_len, expected, level_count)
}
