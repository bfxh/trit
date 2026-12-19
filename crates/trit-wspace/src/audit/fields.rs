//! 审计日志线格式字段解析辅助。
use serde_json::Value;

use super::{hex, limits};
use crate::error::{Error, Result};

pub(super) fn hex_opt(value: Option<u64>) -> String {
    value.map_or_else(|| "无".to_string(), hex)
}

pub(super) fn hex_field(value: &Value, name: &str) -> Result<u64> {
    let text = value
        .get(name)
        .and_then(Value::as_str)
        .ok_or_else(|| Error::Audit(format!("缺少十六进制字段 `{name}`")))?;
    u64::from_str_radix(text, 16)
        .map_err(|_| Error::Audit(format!("`{name}` 不是 16 位十六进制：{text}")))
}

pub(super) fn optional_hex_field(value: &Value, name: &str) -> Result<Option<u64>> {
    match value.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::String(text)) => u64::from_str_radix(text, 16)
            .map(Some)
            .map_err(|_| Error::Audit(format!("`{name}` 不是十六进制：{text}"))),
        Some(_) => Err(Error::Audit(format!("`{name}` 必须是字符串"))),
    }
}

pub(super) fn optional_usize_field(value: &Value, name: &str) -> Result<Option<usize>> {
    match value.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(raw) => {
            let number = raw
                .as_u64()
                .ok_or_else(|| Error::Audit(format!("`{name}` 必须是非负整数")))?;
            usize::try_from(number)
                .map(Some)
                .map_err(|_| Error::Audit(format!("`{name}` 超出 usize")))
        }
    }
}

pub(super) fn parse_oracle(value: &Value) -> Result<Option<Value>> {
    match value.get("oracle") {
        None | Some(Value::Null) => Ok(None),
        Some(raw) => {
            limits::check_logged_oracle(raw)?;
            Ok(Some(raw.clone()))
        }
    }
}

pub(crate) fn usize_field(value: &Value, name: &str) -> Result<usize> {
    let number = value
        .get(name)
        .and_then(Value::as_u64)
        .ok_or_else(|| Error::Audit(format!("缺少整数字段 `{name}`")))?;
    usize::try_from(number).map_err(|_| Error::Audit(format!("`{name}` 超出 usize")))
}
