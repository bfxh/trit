//! 认版本号：`1` 到 `4` 放行，认不出的直接拒绝。

use anyhow::{Context, Result, bail};
use serde_json::Value;

/// 旧证书没有 `schema` 字段，按这一代读。
pub(super) const LEGACY: u64 = 1;

pub(crate) fn verify(value: &Value) -> Result<()> {
    let schema = match &value["schema"] {
        Value::Null => LEGACY,
        other => other.as_u64().context("证书的 schema 必须是正整数")?,
    };
    if !(LEGACY..=super::CURRENT).contains(&schema) {
        bail!(
            "证书 schema {schema} 不认识：本版认 {LEGACY} 到 {}（1 存双表、2 只存 lhs、\
             3 指数可截断、4 系数按 6 bit 编码）",
            super::CURRENT
        );
    }
    Ok(())
}
