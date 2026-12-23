//! 选择器 λ 值解析：JSON 数字转 f32 后必须有限，避免溢出值到装载后才拒绝。

use serde_json::Value;

pub(super) fn parse(key: &str, value: &Value) -> Result<f32, String> {
    let lambda = value.as_f64().ok_or_else(|| format!("键 {key} 需要数字"))? as f32;
    if !lambda.is_finite() {
        return Err(crate::Error::InvalidLambda { lambda }.to_string());
    }
    Ok(lambda)
}
