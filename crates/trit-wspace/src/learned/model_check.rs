//! 打分器 JSON 元数据字段的严格校验（`learned.rs` 的行预算外置）。

use serde_json::Value;

use crate::error::{Error, Result};

use super::FEATURE_NAMES;

/// 校验可选的 `feature_names` 与训练元数据；缺省字段保持旧模型的兼容默认值。
pub(super) fn check(value: &Value) -> Result<(usize, usize, f32)> {
    if let Some(names) = value.get("feature_names") {
        let list = names
            .as_array()
            .ok_or_else(|| Error::Wire("模型 feature_names 必须是数组".into()))?;
        let valid = list.len() == FEATURE_NAMES.len()
            && list
                .iter()
                .zip(FEATURE_NAMES)
                .all(|(item, expected)| item.as_str() == Some(expected));
        if !valid {
            return Err(Error::Wire("模型 feature_names 与特征顺序不符".into()));
        }
    }
    let samples = match value.get("samples") {
        None => 0,
        Some(field) => field
            .as_u64()
            .ok_or_else(|| Error::Wire("模型 samples 必须是非负整数".into()))?
            as usize,
    };
    let epochs = match value.get("epochs") {
        None => 0,
        Some(field) => field
            .as_u64()
            .ok_or_else(|| Error::Wire("模型 epochs 必须是非负整数".into()))?
            as usize,
    };
    let lr = match value.get("lr") {
        None => 0.0,
        Some(field) => {
            let raw = field
                .as_f64()
                .ok_or_else(|| Error::Wire("模型 lr 必须是数字".into()))?;
            let lr = raw as f32;
            if !lr.is_finite() {
                return Err(Error::Wire("模型 lr 非有限".into()));
            }
            lr
        }
    };
    Ok((samples, epochs, lr))
}
