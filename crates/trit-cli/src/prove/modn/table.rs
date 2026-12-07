//! 证书里项表的序列化与反序列化：`[term, coeff]` 的数组，系数按模数校验。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{ModPoly, Term, VAR_COUNT};

pub(super) fn term_from_json(value: &Value) -> Result<Term> {
    let array = value.as_array().context("项应为指数数组")?;
    if array.len() > VAR_COUNT {
        bail!("项最多 {VAR_COUNT} 个指数，收到 {}", array.len());
    }
    let mut term: Term = [0; VAR_COUNT];
    for (index, item) in array.iter().enumerate() {
        term[index] =
            u16::try_from(item.as_u64().context("指数应为非负整数")?).context("指数超出 u16")?;
    }
    Ok(term)
}

pub(super) fn terms_table(poly: &ModPoly) -> Vec<(Term, u64)> {
    poly.terms().map(|(term, coeff)| (*term, *coeff)).collect()
}

pub(super) fn parse_table(value: &Value, modulus: u64) -> Result<Vec<(Term, u64)>> {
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
