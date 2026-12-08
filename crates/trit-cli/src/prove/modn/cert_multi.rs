//! 多模证书的复核：按 `moduli` 并行重算，再比各自的项表。
//!
//! 每一项都要重算：只验一个模数就放行，等于允许证书在别的模数上撒谎。

use anyhow::{Result, bail};
use serde_json::Value;

use super::multi::parallel::judge_all;
use super::table::{parse_table, terms_table};
use crate::output::Format;
use moduli::{moduli_at, tables_at};

mod moduli;
mod tail;

pub(crate) fn check(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let certificate = &value["certificate"];
    let moduli = moduli_at(&certificate["moduli"], "certificate.moduli")?;
    if moduli.len() < 2 {
        bail!("modn-multi 证书至少要有两个模数，收到 {}", moduli.len());
    }
    let field = moduli_at(&value["field"]["moduli"], "field.moduli")?;
    if field != moduli {
        bail!("证书里的 certificate.moduli 与 field.moduli 不一致");
    }
    match verdict {
        "proven" => {
            let left = tables_at(certificate, "lhs")?;
            if left.len() != moduli.len() {
                bail!("证书里的表数与模数个数对不上");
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
                let recorded = parse_table(&left[index], moduli[index])?;
                if terms_table(recomputed_left) != recorded
                    || terms_table(recomputed_right) != recorded
                {
                    bail!("证书里模 {} 的展开表与复算结果不一致", moduli[index]);
                }
            }
            tail::report_proven(lhs_src, rhs_src, &moduli, format)
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明"),
    }
}
