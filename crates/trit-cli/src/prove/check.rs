//! `prove --check` 的两个有限域分支：把证书读回来，用库里的检查器重算。
//!
//! 从 `prove.rs` 拆出来既是行数预算，也贴合职责——这里不判定，只复核。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{
    Certificate, Gf2, Refutation, ResidueCert, ResidueCert2, Verdict, verify_identity,
    verify_residue_cert2,
};

use super::format::parse_u16;
use super::source::{parse_source, to_poly2, to_poly3};
use super::{poly2_from_json, poly2_from_json_list, poly3_from_json, poly3_from_json_list, report};
use crate::output::Format;

pub(super) fn check_gf3(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let lhs = to_poly3(&parse_source(lhs_src)?)?;
    let rhs = to_poly3(&parse_source(rhs_src)?)?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            let result = match certificate["kind"].as_str() {
                Some("identical") => {
                    Verdict::Proven(Certificate::Identical(trit_mdd::IdenticalCert {
                        lhs: lhs.clone(),
                        rhs: rhs.clone(),
                    }))
                }
                Some("residue") => {
                    let cert = ResidueCert {
                        lhs: lhs.clone(),
                        rhs: rhs.clone(),
                        moduli: poly3_from_json_list(&certificate["moduli"])?,
                        lhs_res: poly3_from_json_list(&certificate["lhs_res"])?,
                        rhs_res: poly3_from_json_list(&certificate["rhs_res"])?,
                    };
                    Verdict::Proven(Certificate::Residue(cert))
                }
                other => bail!("未知证书种类 {other:?}"),
            };
            verify_identity(&result, &lhs, &rhs)
                .map(|()| "proven")
                .map_err(anyhow::Error::from)
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let result = Verdict::Refuted(Refutation::ResidueMismatch(trit_mdd::ResidueMismatch {
                modulus: poly3_from_json(&counterexample["modulus"])?,
                lhs: poly3_from_json(&counterexample["lhs"])?,
                rhs: poly3_from_json(&counterexample["rhs"])?,
            }));
            verify_identity(&result, &lhs, &rhs)
                .map(|()| "refuted")
                .map_err(anyhow::Error::from)
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "gf3", None, format)
}

pub(super) fn check_gf2(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let field = value["field"].as_object().context("证书缺少 field")?;
    let width = field["width"].as_u64().context("证书缺少 field.width")?;
    let width = u8::try_from(width).context("field.width 超出 u8")?;
    let modulus_text = field["modulus"]
        .as_str()
        .context("证书缺少 field.modulus")?;
    let field = Gf2::with_modulus(width, parse_u16(modulus_text)?)?;
    let lhs = to_poly2(&parse_source(lhs_src)?, field)?;
    let rhs = to_poly2(&parse_source(rhs_src)?, field)?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            let cert = ResidueCert2 {
                moduli: poly2_from_json_list(field, &certificate["moduli"])?,
                lhs_res: poly2_from_json_list(field, &certificate["lhs_res"])?,
                rhs_res: poly2_from_json_list(field, &certificate["rhs_res"])?,
            };
            verify_residue_cert2(&cert, field, &lhs, &rhs)
                .map(|()| "proven")
                .map_err(anyhow::Error::from)
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let modulus = poly2_from_json(field, &counterexample["modulus"])?;
            let recorded_lhs = poly2_from_json(field, &counterexample["lhs"])?;
            let recorded_rhs = poly2_from_json(field, &counterexample["rhs"])?;
            let check_lhs = lhs.eval_mod(field, &modulus)?;
            let check_rhs = rhs.eval_mod(field, &modulus)?;
            if check_lhs != recorded_lhs || check_rhs != recorded_rhs {
                bail!("证书里的余式与复算结果不一致");
            }
            if recorded_lhs == recorded_rhs {
                bail!("证书声称的反例两侧余式相等");
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "gf2", None, format)
}
