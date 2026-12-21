mod check_state;
use super::super::wire;
use crate::codec::from_wsp;
use crate::error::Result;
use crate::shard::Checkpoint;
use serde_json::Value;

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
    let oracles = match value.get("oracles") {
        None | Some(Value::Null) => Vec::new(),
        Some(raw) => {
            let items = raw
                .as_array()
                .ok_or_else(|| wire("checkpoint `oracles` 必须是数组"))?;
            if items.len() > crate::shard::MAX_SHARD_ORACLES {
                return Err(wire(format!(
                    "checkpoint oracles {} 项超过上限 {}",
                    items.len(),
                    crate::shard::MAX_SHARD_ORACLES
                )));
            }
            for oracle in items {
                crate::audit::limits::check_logged_oracle(oracle)?;
            }
            items.clone()
        }
    };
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
    check_state::check(shard, entries, head, &oracles)?;
    Ok(Checkpoint { shard, entries, head, net: from_wsp(artifact)?, applied, rolled_back, skipped, behavior_checked, oracles })
}
