//! `--mod-n` 证书的复核：按证书里的模数重算并比项表，也重算变量表、系数界与强度。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::expand;

use super::super::report::{Note, report};
use super::ast::to_expr;
use super::cert_form::note;
use super::cert_lhs::verify as verify_lhs;

pub(super) mod claim;
mod cross;
mod refuted;
pub(super) mod vars;

pub(crate) fn check_modn(value: &Value, lhs: &str, rhs: &str, verdict: &str) -> Result<Note> {
    // 多模证书是另一份格式：模数是一列，表也按模数排成数组。
    if value["certificate"]["kind"].as_str() == Some("modn-multi") {
        return super::cert_multi::check(value, lhs, rhs, verdict);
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

    let (lhs, rhs, bound) = cross::normalize(certificate, lhs, rhs, modulus)?;
    let (lhs, rhs) = (to_expr(&lhs)?, to_expr(&rhs)?);
    vars::check(
        &value["field"],
        &vars::computed(&lhs, &rhs),
        &format!("Z/{modulus}Z"),
    )?;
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
            verify_lhs(certificate, &recomputed_lhs, &recomputed_rhs, modulus)?;
            claim::verify(value, claim::recorded(certificate)?, claim::single(bound))?;
            if recomputed_lhs != recomputed_rhs {
                bail!("证书声称证成，但两侧展开并不相等");
            }
            Ok("proven")
        }
        "refuted" => refuted::check(
            certificate,
            value,
            &recomputed_lhs,
            &recomputed_rhs,
            modulus,
        ),
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    let tail = match bound {
        Some(bound) => format!("，系数界 {bound} < {modulus} → 整数恒等"),
        None => "（不是整数恒等）".to_string(),
    };
    let label = format!("Z/{modulus}Z 模展开，{}{tail}", note(certificate));
    report(checked, &label, Some(certificate))
}
