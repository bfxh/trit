//! 组合语义的线格式：行为、脚本、分片检查点。

use serde_json::{Value, json};

use crate::codec::to_wsp;
use crate::error::Result;
use crate::oracle::Behavior;
use crate::shard::Checkpoint;

use super::{parse_rows, trits_text, wire};

/// 行为（逐样本输出）→ JSON。
#[must_use]
pub fn behavior_to_value(behavior: &Behavior) -> Value {
    json!({
        "outputs": behavior
            .outputs()
            .iter()
            .map(|row| trits_text(row))
            .collect::<Vec<_>>(),
    })
}

/// JSON → 行为；`outputs` 每行是 trit 字符串或数组。
pub fn behavior_from_value(value: &Value) -> Result<Behavior> {
    let outputs = value
        .get("outputs")
        .ok_or_else(|| wire("behavior 需要 outputs"))?;
    Ok(Behavior::from_outputs(parse_rows(outputs)?))
}

/// 分片重放检查点 → JSON（工件是 WSP1 文本）。
#[must_use]
pub fn checkpoint_to_value(checkpoint: &Checkpoint) -> Value {
    json!({
        "version": 1,
        "shard": checkpoint.shard,
        "entries": checkpoint.entries,
        "head": format!("{:016x}", checkpoint.head),
        "applied": checkpoint.applied,
        "rolled_back": checkpoint.rolled_back,
        "skipped": checkpoint.skipped,
        "behavior_checked": checkpoint.behavior_checked,
        "oracles": checkpoint.oracles,
        "artifact": to_wsp(&checkpoint.net),
    })
}

mod checkpoint;
pub use checkpoint::checkpoint_from_value;
mod script;
pub use script::{script_from_value, script_report_to_value, script_to_value};
