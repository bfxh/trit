//! `wsp_task_combine` 的 λ 解析与有限性前置校验（从 `combine.rs` 拆出，控制行数）。

use crate::Error;
use serde_json::Value;

#[rustfmt::skip]
pub(super) fn parse_lambdas(args: &Value, task_count: usize) -> Result<Vec<f32>, String> {
    let items = args.get("lambdas").and_then(Value::as_array).ok_or("需要 lambdas 数组")?;
    if items.len() != task_count { return Err(format!("lambdas 数量 {} 与 tasks 数量 {task_count} 不一致", items.len())); }
    let values = items
        .iter()
        .map(|item| {
            item.as_f64()
                .map(|value| value as f32)
                .ok_or_else(|| "lambdas 需要数字数组".to_string())
        })
        .collect::<Result<Vec<_>, _>>()?;
    if let Some(&lambda) = values.iter().find(|value| !value.is_finite()) {
        return Err(Error::InvalidLambda { lambda }.to_string());
    }
    Ok(values)
}
