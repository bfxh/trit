//! 多模证书的复核：核对模数一致，再把「证成」交给逐模重算。

use anyhow::{Result, bail};
use serde_json::Value;

use crate::output::Format;
use moduli::moduli_at;
use proven::check as check_proven;

pub(super) mod digest_check;
mod moduli;
mod proven;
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
    check_proven(value, lhs_src, rhs_src, verdict, format)
}
