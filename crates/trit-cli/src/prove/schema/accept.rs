//! 认版本号：`1`/`2`/`3` 放行，认不出的直接拒绝。

use anyhow::{Context, Result, bail};
use serde_json::Value;

/// 旧证书没有 `schema` 字段，按这一代读。
pub(super) const LEGACY: u64 = 1;
/// 只存 `lhs`、指数向量满写的一代。
pub(super) const DEDUP: u64 = 2;

pub(crate) fn verify(value: &Value) -> Result<()> {
    let schema = match &value["schema"] {
        Value::Null => LEGACY,
        other => other.as_u64().context("证书的 schema 必须是正整数")?,
    };
    if !matches!(schema, LEGACY | DEDUP | super::CURRENT) {
        bail!(
            "证书 schema {schema} 不认识：本版认 {LEGACY}（旧证书）、{DEDUP}（只存 lhs）、\
             {}（指数向量可截断）",
            super::CURRENT
        );
    }
    Ok(())
}
