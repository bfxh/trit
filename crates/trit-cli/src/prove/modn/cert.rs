//! `--mod-n` 证书的复核：按证书里的模数重算，再比项表。
//!
//! 证书只证明「模 `n` 相等」。复核输出里带模数，就是为了不让这句话被读成整数恒等。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{ModPoly, Term, expand};

use super::super::report;
use super::super::source::parse_source;
use super::to_expr;
use crate::output::Format;

fn term_from_json(value: &Value) -> Result<Term> {
    let array = value.as_array().context("项应为 [x, y, z]")?;
    if array.len() != 3 {
        bail!("项必须是三个指数，收到 {}", array.len());
    }
    let mut term: Term = [0; 3];
    for (index, item) in array.iter().enumerate() {
        term[index] =
            u16::try_from(item.as_u64().context("指数应为非负整数")?).context("指数超出 u16")?;
    }
    Ok(term)
}

fn terms_table(poly: &ModPoly) -> Vec<(Term, u64)> {
    poly.terms().map(|(term, coeff)| (*term, *coeff)).collect()
}

fn parse_table(value: &Value, modulus: u64) -> Result<Vec<(Term, u64)>> {
    let mut out = Vec::new();
    for item in value.as_array().context("项表应为数组")? {
        let pair = item.as_array().context("项表元素应为 [term, coeff]")?;
        if pair.len() != 2 {
            bail!("项表元素必须是二元组，收到 {}", pair.len());
        }
        let term = term_from_json(&pair[0])?;
        let coeff = pair[1].as_u64().context("系数应为非负整数")?;
        if coeff >= modulus {
            bail!("证书里的系数 {coeff} 不小于模数 {modulus}");
        }
        out.push((term, coeff));
    }
    out.sort();
    Ok(out)
}

pub(crate) fn check_modn(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let certificate = &value["certificate"];
    let modulus = certificate["modulus"]
        .as_u64()
        .context("证书缺少 certificate.modulus")?;
    // 模数在 `field` 和 `certificate` 各存了一份。两处不一致说明文件被改过一半，
    // 必须先拒——否则改一处模数就能让 `--check` 去复核另一个命题。
    let field_modulus = value["field"]["modulus"]
        .as_u64()
        .context("证书缺少 field.modulus")?;
    if field_modulus != modulus {
        bail!("证书里的 certificate.modulus 与 field.modulus 不一致：{modulus} vs {field_modulus}");
    }

    let lhs = to_expr(&parse_source(lhs_src)?)?;
    let rhs = to_expr(&parse_source(rhs_src)?)?;
    let recomputed_lhs =
        expand(&lhs, modulus).map_err(|error| anyhow::anyhow!("复算左侧时模展开失败：{error}"))?;
    let recomputed_rhs =
        expand(&rhs, modulus).map_err(|error| anyhow::anyhow!("复算右侧时模展开失败：{error}"))?;

    let checked: Result<&'static str> = match verdict {
        "proven" => {
            if certificate["kind"].as_str() != Some("modn-expansion") {
                bail!(
                    "证书种类应为 modn-expansion，收到 {:?}",
                    certificate["kind"].as_str()
                );
            }
            let recorded_lhs = parse_table(&certificate["lhs"], modulus)?;
            let recorded_rhs = parse_table(&certificate["rhs"], modulus)?;
            if terms_table(&recomputed_lhs) != recorded_lhs {
                bail!("证书里的左侧展开表与复算结果不一致");
            }
            if terms_table(&recomputed_rhs) != recorded_rhs {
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
            let recorded_lhs = counterexample["lhs"].as_u64().context("反例 lhs")?;
            let recorded_rhs = counterexample["rhs"].as_u64().context("反例 rhs")?;
            match recomputed_lhs.first_difference(&recomputed_rhs) {
                Some((actual, l, r))
                    if actual == term && l == recorded_lhs && r == recorded_rhs => {}
                _ => bail!("证书里的反例与复算结果不一致"),
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(
        checked,
        &format!("Z/{modulus}Z 模展开（不是整数恒等）"),
        format,
    )
}
