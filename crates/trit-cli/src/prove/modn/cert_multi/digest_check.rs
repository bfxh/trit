//! 摘要证书的复核：声明 `tables=sha256` 时 `lhs` 每项是 64 位十六进制摘要。
//!
//! 只能指出是哪个模数的表对不上，指不到具体项；可验证性也从「表内容」退到「SHA-256 抗碰撞」。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::ModPoly;

use super::super::digest;
use super::super::table::terms_table;

/// 证书有没有声明摘要表；声明了别的形态就直接拒，不让后面猜。
pub(crate) fn declares(certificate: &Value) -> Result<bool> {
    match certificate["tables"].as_str() {
        None => Ok(false),
        Some("sha256") => Ok(true),
        Some(other) => bail!("证书声明的表形态 {other:?} 不认识"),
    }
}

/// 摘要形态先自检：每个模数一项，必须是 64 位十六进制——写成别的形状就拒。
pub(crate) fn validate(lhs: &[Value]) -> Result<()> {
    for item in lhs {
        let text = item.as_str().context("摘要应为字符串")?;
        if text.len() != 64 || !text.bytes().all(|byte| byte.is_ascii_hexdigit()) {
            bail!("证书里的摘要应为 64 位十六进制，收到 {text:?}");
        }
    }
    Ok(())
}

/// 复算这张表，跟证书里记的那一条摘要对齐；对不上就点名是哪个模数。
pub(crate) fn matches(recorded: &Value, poly: &ModPoly, modulus: u64) -> Result<()> {
    let text = recorded.as_str().context("摘要应为字符串")?;
    if digest::table(&terms_table(poly)) == text {
        return Ok(());
    }
    bail!("证书里模 {modulus} 的摘要与复算结果不一致")
}
