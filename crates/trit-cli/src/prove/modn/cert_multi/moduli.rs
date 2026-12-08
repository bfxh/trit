//! 多模证书里两处 JSON 形状的解析：形状不对就先拒，别让后面猜。
//!
//! `moduli` 在 `field` 和 `certificate` 各存一份，两张表按模数顺序排成数组。

use anyhow::{Context, Result};
use serde_json::Value;

/// 读一列模数；`field` 只用来拼错误信息。
pub(super) fn moduli_at(node: &Value, field: &str) -> Result<Vec<u64>> {
    node.as_array()
        .with_context(|| format!("证书缺少 {field}"))?
        .iter()
        .map(|m| m.as_u64().context("模数应为非负整数"))
        .collect()
}

/// 读证书里的 `lhs` / `rhs`：一列按模数排好的项表。
pub(super) fn tables_at<'a>(certificate: &'a Value, field: &str) -> Result<&'a Vec<Value>> {
    certificate[field]
        .as_array()
        .with_context(|| format!("证书缺少 certificate.{field}"))
}
