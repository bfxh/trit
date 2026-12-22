//! 组合语义的线格式：行为、脚本、分片检查点。

use serde_json::{Value, json};

use crate::codec::to_wsp;
use crate::shard::Checkpoint;

use super::wire;

mod behavior;
mod checkpoint;
pub use behavior::{behavior_from_value, behavior_to_value};
pub use checkpoint::checkpoint_from_value;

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

mod script;
pub use script::{script_from_value, script_report_to_value, script_to_value};
