//! `--mod-n` 证书的复核：按证书里的模数重算，再比项表。证书只证明「模 `n` 相等」；
//! 复核既重算这张表，也重算系数界——界够小的时候，模相等就是整数恒等。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::expand;

use super::super::PExpr;
use super::super::expr_ops::to_fraction;
use super::super::report;
use super::super::source::parse_source;
use super::ast::to_expr;
use super::table::{parse_table, term_from_json, terms_table};
use crate::output::Format;

pub(crate) fn check_modn(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    // 多模证书是另一份格式：模数是一列，表也按模数排成数组。
    if value["certificate"]["kind"].as_str() == Some("modn-multi") {
        return super::cert_multi::check(value, lhs_src, rhs_src, verdict, format);
    }
    let certificate = &value["certificate"];
    let modulus = certificate["modulus"]
        .as_u64()
        .context("证书缺少 certificate.modulus")?;
    // 模数在 `field` 和 `certificate` 各存一份，不一致说明被改过一半，先拒。
    let field_modulus = value["field"]["modulus"]
        .as_u64()
        .context("证书缺少 field.modulus")?;
    if field_modulus != modulus {
        bail!("证书里的 certificate.modulus 与 field.modulus 不一致：{modulus} vs {field_modulus}");
    }

    // 证书里的项表是**交叉相乘后**的多项式展开：有理式的证书必须按同一步重算。
    let (lhs, rhs) = if certificate["form"].as_str() == Some("cross") {
        let (ln, ld) = to_fraction(&parse_source(lhs_src)?);
        let (rn, rd) = to_fraction(&parse_source(rhs_src)?);
        (
            PExpr::Mul(Box::new(ln), Box::new(rd)),
            PExpr::Mul(Box::new(rn), Box::new(ld)),
        )
    } else {
        (parse_source(lhs_src)?, parse_source(rhs_src)?)
    };
    let bound = super::width::integer_bound(&lhs, &rhs, modulus);
    let lhs = to_expr(&lhs)?;
    let rhs = to_expr(&rhs)?;
    let recomputed_lhs =
        expand(&lhs, modulus).map_err(|error| anyhow::anyhow!("复算左侧时模展开失败：{error}"))?;
    let recomputed_rhs =
        expand(&rhs, modulus).map_err(|error| anyhow::anyhow!("复算右侧时模展开失败：{error}"))?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let kind = certificate["kind"].as_str();
            if kind != Some("modn-expansion") {
                bail!("证书种类应为 modn-expansion，收到 {kind:?}");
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
    let tail = match bound {
        Some(bound) => format!("，系数界 {bound} < {modulus} → 整数恒等"),
        None => "（不是整数恒等）".to_string(),
    };
    report(checked, &format!("Z/{modulus}Z 模展开{tail}"), format)
}
