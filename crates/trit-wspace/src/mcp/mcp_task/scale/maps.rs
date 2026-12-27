//! `wsp_task_scale` 映射 / 模式选择器前置解析：先于装载 base / tuned 完成。

use std::collections::BTreeMap;

use crate::scale::UnitPattern;
use crate::scale::selectors::{maps, patterns};
use serde_json::{Map, Value};

pub(super) struct Maps {
    pub row_map: Option<BTreeMap<(usize, usize), f32>>,
    pub block_map: Option<BTreeMap<(usize, usize, usize), f32>>,
    pub row_patterns: Option<Vec<UnitPattern>>,
    pub block_patterns: Option<Vec<UnitPattern>>,
}

#[rustfmt::skip]
fn object<'a>(args: &'a Value, key: &str) -> Result<Option<&'a Map<String, Value>>, String> {
    match args.get(key) {
        None => Ok(None),
        Some(value) => value
            .as_object()
            .map(Some)
            .ok_or_else(|| format!("{key} 需要 JSON 对象")),
    }
}

#[rustfmt::skip]
pub(super) fn parse(args: &Value) -> Result<Maps, String> {
    let row_map = object(args, "row_lambdas_map")?
        .map(maps::parse_row_map)
        .transpose()?;
    let block_map = object(args, "block_lambdas_map")?
        .map(maps::parse_block_map)
        .transpose()?;
    let row_patterns = object(args, "row_lambdas_patterns")?
        .map(|object| patterns::parse_unit_patterns(object, 2))
        .transpose()?;
    let block_patterns = object(args, "block_lambdas_patterns")?
        .map(|object| patterns::parse_unit_patterns(object, 3))
        .transpose()?;
    Ok(Maps { row_map, block_map, row_patterns, block_patterns })
}
#[rustfmt::skip] #[cfg(test)] #[path = "scale_tests.rs"] mod scale_tests;
