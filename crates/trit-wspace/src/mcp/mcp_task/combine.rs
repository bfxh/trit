//! MCP `wsp_task_combine`：任务向量按 λ 组合（从 `mcp_task.rs` 拆出，控制行数）。

use super::super::{Mcp, err};
use super::task_guard;
use crate::{Patch, to_wsp, wire};
use serde_json::{Value, json};

pub(crate) fn task_combine(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let base = mc.load_key(args, "base")?;
    let task_values = args
        .get("tasks")
        .and_then(Value::as_array)
        .ok_or("需要 tasks 数组")?;
    let lambdas: Vec<f32> = args
        .get("lambdas")
        .and_then(Value::as_array)
        .ok_or("需要 lambdas 数组")?
        .iter()
        .map(|item| {
            item.as_f64()
                .map(|value| value as f32)
                .ok_or_else(|| "lambdas 需要数字数组".to_string())
        })
        .collect::<Result<Vec<_>, _>>()?;
    if task_values.len() != lambdas.len() {
        return Err(format!(
            "lambdas 数量 {} 与 tasks 数量 {} 不一致",
            lambdas.len(),
            task_values.len()
        ));
    }
    task_guard::check_batch(&base, task_values.len(), false)?;
    let mut tasks = Vec::with_capacity(task_values.len());
    for item in task_values {
        let text = item.as_str().ok_or("tasks 需要字符串数组")?;
        let net = mc.parse_text(text)?;
        tasks.push(crate::task::TaskVector::between(&base, &net).map_err(err)?);
    }
    let merged = crate::scale::combine_tasks(&base, &tasks, &lambdas).map_err(err)?;
    let patch = Patch::diff(&base, &merged).map_err(err)?;
    Ok(json!({
        "lambdas": lambdas,
        "summary": wire::net_summary(&merged),
        "patch": wire::patch_to_value(&patch),
        "cost": wire::cost_to_value(&patch.cost(&base)),
        "artifact": to_wsp(&merged),
    }))
}
