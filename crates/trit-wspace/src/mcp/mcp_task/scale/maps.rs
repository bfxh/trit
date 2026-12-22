//! `wsp_task_scale` 映射 / 模式选择器前置解析：先于装载 base / tuned 完成。

use std::collections::BTreeMap;

use crate::scale::UnitPattern;
use crate::scale::selectors::{parse_block_map, parse_row_map, parse_unit_patterns};
use serde_json::Value;

pub(super) struct Maps {
    pub row_map: Option<BTreeMap<(usize, usize), f32>>,
    pub block_map: Option<BTreeMap<(usize, usize, usize), f32>>,
    pub row_patterns: Option<Vec<UnitPattern>>,
    pub block_patterns: Option<Vec<UnitPattern>>,
}

pub(super) fn parse(args: &Value) -> Result<Maps, String> {
    let row_map = args
        .get("row_lambdas_map")
        .and_then(Value::as_object)
        .map(parse_row_map)
        .transpose()?;
    let block_map = args
        .get("block_lambdas_map")
        .and_then(Value::as_object)
        .map(parse_block_map)
        .transpose()?;
    let row_patterns = args
        .get("row_lambdas_patterns")
        .and_then(Value::as_object)
        .map(|object| parse_unit_patterns(object, 2))
        .transpose()?;
    let block_patterns = args
        .get("block_lambdas_patterns")
        .and_then(Value::as_object)
        .map(|object| parse_unit_patterns(object, 3))
        .transpose()?;
    Ok(Maps {
        row_map,
        block_map,
        row_patterns,
        block_patterns,
    })
}
