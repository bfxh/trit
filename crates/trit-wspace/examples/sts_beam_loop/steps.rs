//! 编辑步骤的 JSON 序列化（支持单坐标与双坐标动作）。

use serde_json::{Value, json};

use crate::search::{Change, Step};

fn change_json(step: usize, part: usize, change: &Change, score: f32) -> Value {
    json!({
        "step": step,
        "change": part,
        "row": change.row,
        "col": change.col,
        "from": change.from,
        "to": change.to,
        "kind": if change.bias { "bias" } else { "weight" },
        "policy_score": score,
    })
}

pub(crate) fn steps_json(steps: &[Step]) -> Vec<Value> {
    let mut out = Vec::new();
    for (step_index, step) in steps.iter().enumerate() {
        for (part, change) in step.changes.iter().enumerate() {
            out.push(change_json(step_index + 1, part + 1, change, step.score));
        }
    }
    out
}

pub(crate) fn round_changes_json(steps: &[Step], start: usize) -> Vec<Value> {
    let mut out = Vec::new();
    for (offset, step) in steps[start..].iter().enumerate() {
        for (part, change) in step.changes.iter().enumerate() {
            out.push(change_json(
                start + offset + 1,
                part + 1,
                change,
                step.score,
            ));
        }
    }
    out
}
