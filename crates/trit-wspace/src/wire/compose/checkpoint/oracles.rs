//! 检查点 oracle 表：状态校验前只取原始数组判断空表，通过后再逐项验证并克隆。

use serde_json::Value;

use crate::error::Result;
use crate::shard::MAX_SHARD_ORACLES;
use crate::wire::wire;

pub(super) fn raw(value: &Value) -> Result<Option<&Vec<Value>>> {
    match value.get("oracles") {
        None | Some(Value::Null) => Ok(None),
        Some(raw) => raw
            .as_array()
            .map(Some)
            .ok_or_else(|| wire("checkpoint `oracles` 必须是数组")),
    }
}

pub(super) fn parse(items: Option<&Vec<Value>>) -> Result<Vec<Value>> {
    let Some(items) = items else {
        return Ok(Vec::new());
    };
    if items.len() > MAX_SHARD_ORACLES {
        return Err(wire(format!(
            "checkpoint oracles {} 项超过上限 {MAX_SHARD_ORACLES}",
            items.len()
        )));
    }
    for oracle in items {
        crate::audit::limits::check_logged_oracle(oracle)?;
    }
    Ok(items.clone())
}
