//! 摘要证书的复核：声明 `tables=sha256` 时 `lhs` 每项是「项数:64 位十六进制」。
//!
//! 项数前缀把「表里多/少一项」和「某个系数被改」分开报；没有前缀的旧证书照样认。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::ModPoly;

use super::digest;
use super::table::terms_table;

/// 把 `6670:c5ea…` 拆成（项数, 摘要）；旧证书只有摘要，项数给 `None`。
fn split(text: &str) -> (Option<u64>, &str) {
    match text.split_once(':') {
        Some((count, hex)) => match count.parse() {
            Ok(count) => (Some(count), hex),
            Err(_) => (None, text),
        },
        None => (None, text),
    }
}

/// 证书有没有声明摘要表；声明了别的形态就直接拒，不让后面猜。
pub(super) fn declares(certificate: &Value) -> Result<bool> {
    match certificate["tables"].as_str() {
        None => Ok(false),
        Some("sha256") => Ok(true),
        Some(other) => bail!("证书声明的表形态 {other:?} 不认识"),
    }
}

/// 摘要形态先自检：每项是「项数:64 位十六进制」，纯 64 位十六进制的旧写法也认。
pub(super) fn validate(lhs: &[Value]) -> Result<()> {
    for item in lhs {
        let text = item.as_str().context("摘要应为字符串")?;
        let (_, hex) = split(text);
        if hex.len() != 64 || !hex.bytes().all(|byte| byte.is_ascii_hexdigit()) {
            bail!("证书里的摘要应为 64 位十六进制，收到 {text:?}");
        }
    }
    Ok(())
}

/// 复算这张表：先对项数，再对摘要；对不上就点名是哪个模数。
pub(super) fn matches(recorded: &Value, poly: &ModPoly, modulus: u64) -> Result<()> {
    let text = recorded.as_str().context("摘要应为字符串")?;
    let (count, hex) = split(text);
    let table = terms_table(poly);
    if let Some(count) = count.filter(|count| *count as usize != table.len()) {
        bail!(
            "证书里模 {modulus} 的表有 {count} 项，复算得到 {} 项",
            table.len()
        );
    }
    if digest::table(&table) != hex {
        bail!("证书里模 {modulus} 的摘要与复算结果不一致");
    }
    Ok(())
}
