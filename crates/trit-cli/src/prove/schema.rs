//! 证书的格式版本位：`schema` 写进每份证书，`--check` 先认它，再按 `backend` 分派。
//!
//! 版本 1 是旧证书——证成时 `lhs`/`rhs` 各存一份；版本 2 起证成只存 `lhs`。两代的复核
//! 逻辑一致（复核器只读 `lhs`），所以旧证书照样过。版本号的作用不是区分这两代，而是让
//! **以后真正不兼容的改动**有地方声明，而不是赌旧复核器恰好能读懂新证书。

use anyhow::{Context, Result, bail};
use serde_json::Value;

/// 本版写出的证书都带这个版本号。
pub(crate) const CURRENT: u64 = 2;
/// 旧证书没有 `schema` 字段，按这一代读。
const LEGACY: u64 = 1;

pub(crate) fn verify(value: &Value) -> Result<()> {
    let schema = match &value["schema"] {
        Value::Null => LEGACY,
        other => other.as_u64().context("证书的 schema 必须是正整数")?,
    };
    if schema != LEGACY && schema != CURRENT {
        bail!("证书 schema {schema} 不认识：本版只认 {LEGACY}（旧证书）与 {CURRENT}（只存 lhs）");
    }
    Ok(())
}
