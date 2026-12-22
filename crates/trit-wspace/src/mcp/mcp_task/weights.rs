//! `wsp_task_merge` 权重数组的长度与有限性前置校验：先比长度，再分配并转 f32。

use crate::Error;
use serde_json::Value;

pub(super) fn parse(raws: &[Value], args: &Value) -> Result<Option<Vec<f32>>, String> {
    let items = match args.get("weights") {
        None | Some(Value::Null) => return Ok(None),
        Some(Value::Array(items)) => items,
        Some(_) => return Err("weights 必须是数字数组".into()),
    };
    if items.len() != raws.len() {
        return Err(format!(
            "weights 数量 {} 与 tasks 数量 {} 不一致",
            items.len(),
            raws.len()
        ));
    }
    let mut parsed = Vec::with_capacity(items.len());
    for (index, item) in items.iter().enumerate() {
        let raw = item.as_f64().ok_or("weights 必须全是数字")?;
        let value = raw as f32;
        if !value.is_finite() || value < 0.0 {
            return Err(Error::InvalidWeight {
                index,
                weight: value,
            }
            .to_string());
        }
        parsed.push(value);
    }
    Ok(Some(parsed))
}
