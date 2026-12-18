//! 组合语义的线格式：行为、脚本、分片检查点。

use serde_json::{Value, json};

use crate::codec::{from_wsp, to_wsp};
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

/// JSON → 检查点。
#[rustfmt::skip] pub fn checkpoint_from_value(value: &Value) -> Result<Checkpoint> {
    let version = value
        .get("version")
        .and_then(Value::as_u64)
        .ok_or_else(|| wire("checkpoint 缺少 version"))?;
    if version != 1 {
        return Err(wire(format!("checkpoint 版本 {version}（当前 1）")));
    }
    let field = |name: &str| {
        value
            .get(name)
            .and_then(Value::as_u64)
            .ok_or_else(|| wire(format!("checkpoint 缺少 `{name}`")))
    };
    let head_text = value
        .get("head")
        .and_then(Value::as_str)
        .ok_or_else(|| wire("checkpoint 缺少 `head`"))?;
    let head = u64::from_str_radix(head_text, 16)
        .map_err(|_| wire(format!("checkpoint `head` 不是十六进制：{head_text}")))?;
    let artifact = value
        .get("artifact")
        .and_then(Value::as_str)
        .ok_or_else(|| wire("checkpoint 缺少 `artifact`"))?;
    let oracles = value
        .get("oracles")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    for oracle in &oracles {
        super::oracle_from_value(oracle)?;
    }
    let (shard, entries) = (
        usize::try_from(field("shard")?).map_err(|_| wire("checkpoint shard 超出 usize"))?,
        usize::try_from(field("entries")?).map_err(|_| wire("checkpoint entries 超出 usize"))?,
    );
    let applied = usize::try_from(field("applied").unwrap_or(0)).map_err(|_| wire("checkpoint applied 超出 usize"))?;
    let rolled_back = usize::try_from(field("rolled_back").unwrap_or(0)).map_err(|_| wire("checkpoint rolled_back 超出 usize"))?;
    let skipped = usize::try_from(field("skipped").unwrap_or(0)).map_err(|_| wire("checkpoint skipped 超出 usize"))?;
    let behavior_checked = usize::try_from(field("behavior_checked").unwrap_or(0)).map_err(|_| wire("checkpoint behavior_checked 超出 usize"))?;
    if applied.checked_add(rolled_back).and_then(|n| n.checked_add(skipped)) != Some(entries) || behavior_checked > entries {
        return Err(wire("checkpoint 计数与 entries 不一致或溢出"));
    }
    Ok(Checkpoint { shard, entries, head, net: from_wsp(artifact)?, applied, rolled_back, skipped, behavior_checked, oracles })
}

mod script;
pub use script::{script_from_value, script_report_to_value, script_to_value};
