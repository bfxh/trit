//! 行/块映射选择器解析：统一键数上限，避免大 JSON 映射先放大为 BTreeMap。
mod parse;
pub(crate) use parse::{parse_block_map, parse_row_map};

/// 行/块映射选择器的键数上限，与模式选择器上限保持一致。
pub(crate) const MAX_SELECTOR_ENTRIES: usize = 4096;
