//! `wsp_task_scale` 数组 λ 前置校验：逐项检查数字与 f32 有限性，不提前物化向量。

use serde_json::Value;

pub(super) fn check(args: &Value, key: &str) -> Result<(), String> {
    let Some(value) = args.get(key) else {
        return Ok(());
    };
    let items = value
        .as_array()
        .ok_or_else(|| format!("{key} 需要数字数组"))?;
    for item in items {
        let lambda = item.as_f64().ok_or_else(|| format!("{key} 需要数字数组"))? as f32;
        if !lambda.is_finite() {
            return Err(crate::Error::InvalidLambda { lambda }.to_string());
        }
    }
    Ok(())
}
