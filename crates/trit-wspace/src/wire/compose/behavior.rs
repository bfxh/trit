//! 行为线格式：逐样本输出行与验证集样本数上限。

use serde_json::{Value, json};

use crate::error::Result;
use crate::oracle::{Behavior, MAX_SAMPLES};

use super::super::{parse_rows, trits_text, wire};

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

/// JSON → 行为；`outputs` 每行是 trit 字符串或数组，行数上限与验证集一致。
pub fn behavior_from_value(value: &Value) -> Result<Behavior> {
    let outputs = value
        .get("outputs")
        .ok_or_else(|| wire("behavior 需要 outputs"))?;
    if let Some(rows) = outputs.as_array()
        && rows.len() > MAX_SAMPLES
    {
        return Err(wire(format!(
            "behavior outputs 行数 {} 超过上限 {MAX_SAMPLES}",
            rows.len()
        )));
    }
    Ok(Behavior::from_outputs(parse_rows(outputs)?))
}
