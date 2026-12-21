//! 检查点可选计数字段：缺失按 0，出现时必须是非负整数；错误类型不能被吞成 0。

use super::super::wire;
use crate::error::Result;
use serde_json::Value;

fn optional(value: &Value, name: &str) -> Result<usize> {
    match value.get(name) {
        None | Some(Value::Null) => Ok(0),
        Some(raw) => {
            let number = raw
                .as_u64()
                .ok_or_else(|| wire(format!("checkpoint `{name}` 必须是非负整数")))?;
            usize::try_from(number).map_err(|_| wire(format!("checkpoint {name} 超出 usize")))
        }
    }
}

pub(super) fn parse(value: &Value, entries: usize) -> Result<(usize, usize, usize, usize)> {
    let applied = optional(value, "applied")?;
    let rolled_back = optional(value, "rolled_back")?;
    let skipped = optional(value, "skipped")?;
    let behavior_checked = optional(value, "behavior_checked")?;
    if applied
        .checked_add(rolled_back)
        .and_then(|n| n.checked_add(skipped))
        != Some(entries)
        || behavior_checked > entries
    {
        return Err(wire("checkpoint 计数与 entries 不一致或溢出"));
    }
    Ok((applied, rolled_back, skipped, behavior_checked))
}
