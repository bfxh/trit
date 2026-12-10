//! 「证成」的复核：每个模数各重算一次，再比各自的表（摘要模式比摘要）。

use super::super::cert_form::note;
use super::super::digest_check::{declares, matches, validate};
use super::super::multi::parallel::judge_all;
use super::super::table::{parse_table, terms_table};
use super::moduli::{moduli_at, tables_at};
use super::tail;
use crate::output::Format;
use anyhow::{Result, bail};
use serde_json::Value;

pub(super) fn check(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    if verdict != "proven" {
        bail!("证书结论 {verdict:?} 没有可复核的证明");
    }
    let certificate = &value["certificate"];
    let moduli = moduli_at(&certificate["moduli"], "certificate.moduli")?;
    let digest_mode = declares(certificate)?;
    let left = tables_at(certificate, "lhs")?;
    if left.len() != moduli.len() {
        bail!("证书里的表数与模数个数对不上");
    }
    if digest_mode {
        validate(left)?;
    }
    let (proven, first_bad) = judge_all(lhs_src, rhs_src, &moduli, None)?;
    if let Some(modulus) = first_bad {
        bail!("证书声称证成，但模 {modulus} 下两侧展开并不相等");
    }
    for (index, judged) in proven.iter().enumerate() {
        let (Some(recomputed_left), Some(recomputed_right)) =
            (judged.lhs.as_ref(), judged.rhs.as_ref())
        else {
            bail!("模 {} 下复核没能展开，证书不能采信", moduli[index]);
        };
        if digest_mode {
            matches(&left[index], recomputed_left, moduli[index])?;
            matches(&left[index], recomputed_right, moduli[index])?;
            continue;
        }
        let recorded = parse_table(&left[index], moduli[index])?;
        if terms_table(recomputed_left) != recorded || terms_table(recomputed_right) != recorded {
            bail!("证书里模 {} 的展开表与复算结果不一致", moduli[index]);
        }
    }
    tail::report_proven(lhs_src, rhs_src, &moduli, &note(certificate), format)
}
