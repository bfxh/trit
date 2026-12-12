//! 证伪证书的复核：先逐项复算两张表，再按指数向量字典序找第一个系数不同的项，
//! 与 `counterexample` 记录的项、两侧系数比对。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::ModPoly;

use super::super::table::{parse_table, term_from_json, terms_table};

/// 证伪分支：`certificate` 必须两侧各有一张表，`counterexample` 必须与复算结果逐字对上。
pub(super) fn check(
    certificate: &Value,
    value: &Value,
    lhs: &ModPoly,
    rhs: &ModPoly,
    modulus: u64,
) -> Result<&'static str> {
    let kind = certificate["kind"].as_str();
    if kind != Some("modn-expansion") {
        bail!("证书种类应为 modn-expansion，收到 {kind:?}");
    }
    if parse_table(&certificate["lhs"], modulus)? != terms_table(lhs) {
        bail!("证书里的左侧展开表与复算结果不一致");
    }
    if parse_table(&certificate["rhs"], modulus)? != terms_table(rhs) {
        bail!("证书里的右侧展开表与复算结果不一致");
    }
    let counterexample = value
        .get("counterexample")
        .context("证伪证书缺 counterexample")?;
    // 反例记的模数与证书的模数各存一份，不一致说明被改过一半，先拒。
    let refuted_modulus = counterexample["modulus"].as_u64().context("反例 modulus")?;
    if refuted_modulus != modulus {
        bail!("反例里的 modulus 与 certificate.modulus 不一致：{refuted_modulus} vs {modulus}");
    }
    let term = term_from_json(&counterexample["term"])?;
    let recorded_lhs = counterexample["lhs"].as_u64().context("反例 lhs")?;
    let recorded_rhs = counterexample["rhs"].as_u64().context("反例 rhs")?;
    match lhs.first_difference(rhs) {
        Some((actual, l, r)) if actual == term && l == recorded_lhs && r == recorded_rhs => {}
        _ => bail!("证书里的反例与复算结果不一致"),
    }
    Ok("refuted")
}
