//! `--check` 的 `Z` 分支：重算两侧（同样先交叉相乘），逐项比对证书里的展开表。

use anyhow::{Result, bail};
use serde_json::Value;

use super::int::{mul, parse_i128_field, term_from_json, terms_from_json, to_rat};
use super::report;
use super::source::parse_source;
use crate::output::Format;

/// `--check` 的 `Z` 分支：重算两侧（同样先交叉相乘），逐项比对证书里的展开表。
pub(crate) fn check_z(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let lhs_rat = to_rat(&parse_source(lhs_src)?);
    let rhs_rat = to_rat(&parse_source(rhs_src)?);
    let lhs = mul(lhs_rat.num, rhs_rat.den);
    let rhs = mul(rhs_rat.num, lhs_rat.den);
    let recomputed_lhs = lhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算左侧时{reason}"))?;
    let recomputed_rhs = rhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算右侧时{reason}"))?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            if certificate["kind"].as_str() != Some("expansion") {
                bail!(
                    "证书种类应为 expansion，收到 {:?}",
                    certificate["kind"].as_str()
                );
            }
            let recorded_lhs = terms_from_json(&certificate["lhs"])?;
            let recorded_rhs = terms_from_json(&certificate["rhs"])?;
            if recomputed_lhs != recorded_lhs {
                bail!("证书里的左侧展开表与复算结果不一致");
            }
            if recomputed_rhs != recorded_rhs {
                bail!("证书里的右侧展开表与复算结果不一致");
            }
            if recomputed_lhs != recomputed_rhs {
                bail!("证书声称证成，但两侧展开并不相等");
            }
            Ok("proven")
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let term = term_from_json(&counterexample["term"])?;
            let recorded_lhs = parse_i128_field(&counterexample["lhs"], "反例 lhs")?;
            let recorded_rhs = parse_i128_field(&counterexample["rhs"], "反例 rhs")?;
            match recomputed_lhs.first_difference(&recomputed_rhs) {
                Some((actual, l, r))
                    if actual == term && l == recorded_lhs && r == recorded_rhs => {}
                _ => bail!("证书里的反例与复算结果不一致"),
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "z", None, format)
}
