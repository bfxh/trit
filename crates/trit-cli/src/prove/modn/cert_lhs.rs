//! 单模证书里 `lhs` 那一项的复核：摘要形态验一条摘要，表形态逐项比对。
//!
//! 多模证书的表按模数排成数组，走 `cert_multi`；这里只收口单模这一种。

use anyhow::{Result, bail};
use serde_json::Value;
use trit_mdd::ModPoly;

use super::cert_multi::digest_check::{declares, matches, validate};
use super::table::{parse_table, terms_table};

pub(super) fn verify(
    certificate: &Value,
    lhs: &ModPoly,
    rhs: &ModPoly,
    modulus: u64,
) -> Result<()> {
    if declares(certificate)? {
        validate(std::slice::from_ref(&certificate["lhs"]))?;
        matches(&certificate["lhs"], lhs, modulus)?;
        return matches(&certificate["lhs"], rhs, modulus);
    }
    let recorded = parse_table(&certificate["lhs"], modulus)?;
    if terms_table(lhs) != recorded || terms_table(rhs) != recorded {
        bail!("证书里的展开表与复算结果不一致");
    }
    Ok(())
}
