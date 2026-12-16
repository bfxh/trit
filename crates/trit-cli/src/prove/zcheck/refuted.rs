//! `--check` 的 `Z` 证伪分支：两张表先逐项复算，再按字典序认第一个系数不同的项。

use anyhow::{Result, bail};
use serde_json::Value;
use trit_mdd::MultiPoly;

use super::super::int::{parse_i128_field, term_from_json, terms_from_json};

/// 证伪证书：`certificate` 的两张表必须与复算结果一致，`counterexample` 必须点名
/// 第一个系数不同的项，且两侧系数与记录一致。
pub(super) fn check(
    value: &Value,
    recomputed_lhs: &MultiPoly,
    recomputed_rhs: &MultiPoly,
) -> Result<&'static str> {
    let certificate = &value["certificate"];
    if certificate["kind"].as_str() != Some("expansion") {
        bail!(
            "证书种类应为 expansion，收到 {:?}",
            certificate["kind"].as_str()
        );
    }
    if recomputed_lhs != &terms_from_json(&certificate["lhs"])? {
        bail!("证书里的左侧展开表与复算结果不一致");
    }
    if recomputed_rhs != &terms_from_json(&certificate["rhs"])? {
        bail!("证书里的右侧展开表与复算结果不一致");
    }
    let counterexample = &value["counterexample"];
    let term = term_from_json(&counterexample["term"])?;
    let recorded_lhs = parse_i128_field(&counterexample["lhs"], "反例 lhs")?;
    let recorded_rhs = parse_i128_field(&counterexample["rhs"], "反例 rhs")?;
    match recomputed_lhs.first_difference(recomputed_rhs) {
        Some((actual, l, r)) if actual == term && l == recorded_lhs && r == recorded_rhs => {}
        _ => bail!("证书里的反例与复算结果不一致"),
    }
    Ok("refuted")
}
