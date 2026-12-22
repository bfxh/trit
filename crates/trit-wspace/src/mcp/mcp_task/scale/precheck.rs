//! `wsp_task_scale` 参数前置校验与 λ 数组解析（从 `scale.rs` 拆出，控制行数）。

use crate::scale::guard::MAX_SCAN_LAMBDAS;
use serde_json::Value;

pub(super) fn precheck(args: &Value) -> Result<Option<Vec<f32>>, String> {
    let selectors = [
        "lambda",
        "lambdas",
        "layer_lambdas",
        "row_lambdas",
        "block_lambdas",
        "row_lambdas_map",
        "block_lambdas_map",
        "row_lambdas_patterns",
        "block_lambdas_patterns",
    ];
    if selectors
        .iter()
        .filter(|name| args.get(**name).is_some())
        .count()
        > 1
    {
        return Err("lambda/lambdas/layer_lambdas/row_lambdas/block_lambdas 以及 map/patterns 选择器只能给一个".into());
    }
    if [
        "block_lambdas",
        "block_lambdas_map",
        "block_lambdas_patterns",
    ]
    .iter()
    .any(|name| args.get(*name).is_some())
        && args.get("block_size").and_then(Value::as_u64).is_none()
    {
        return Err("block_size 需要正整数".into());
    }
    for key in ["layer_lambdas", "row_lambdas", "block_lambdas"] {
        if let Some(value) = args.get(key)
            && !value.is_array()
        {
            return Err(format!("{key} 需要数字数组"));
        }
    }
    if let Some(lambda) = args.get("lambda").and_then(Value::as_f64).map(|v| v as f32)
        && !lambda.is_finite()
    {
        return Err(crate::Error::InvalidLambda { lambda }.to_string());
    }
    let Some(raw) = args.get("lambdas") else {
        return Ok(None);
    };
    let items = raw.as_array().ok_or("lambdas 需要数字数组")?;
    if items.len() > MAX_SCAN_LAMBDAS {
        return Err(format!(
            "任务缩放 λ 扫描数量 {} 超过上限 {MAX_SCAN_LAMBDAS}",
            items.len()
        ));
    }
    let values = parse(items, "lambdas")?;
    if let Some(&lambda) = values.iter().find(|lambda| !lambda.is_finite()) {
        return Err(crate::Error::InvalidLambda { lambda }.to_string());
    }
    Ok(Some(values))
}

pub(super) fn raw<'a>(args: &'a Value, key: &str) -> Option<&'a [Value]> {
    args.get(key).and_then(Value::as_array).map(Vec::as_slice)
}

pub(super) fn parse(values: &[Value], key: &str) -> Result<Vec<f32>, String> {
    let mut out = Vec::with_capacity(values.len());
    for item in values {
        out.push(item.as_f64().ok_or_else(|| format!("{key} 需要数字数组"))? as f32);
    }
    Ok(out)
}
