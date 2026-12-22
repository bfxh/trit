//! 任务缩放选择器的共享解析：MCP 与 CLI 共用同一套键、数值、重复坐标与模式段规则。

mod maps;
mod patterns;
pub(crate) use maps::{parse_block_map, parse_row_map};
pub(crate) use patterns::parse_unit_patterns;
