//! `Z[x,y,z]` 证书的序列化：展开表与反例字段的 JSON ↔ 内部类型。
//!
//! `i128` 超出 `serde_json` 的整数表示范围，所以系数一律写成十进制字符串；
//! 指数向量压成 `"a,b,c"` 当 key；四维以上按最高非零维裁到 4..8 个数，三维仍是三个。

use anyhow::{Context, Result, bail};
use serde_json::{Map, Value, json};
use trit_mdd::{MultiPoly, Term, VAR_COUNT, term_axes};

pub(crate) fn terms_json(poly: &MultiPoly) -> Value {
    let mut map = Map::new();
    for (&term, &coeff) in poly.terms() {
        map.insert(term_key(&term), json!(coeff.to_string()));
    }
    Value::Object(map)
}

fn term_key(term: &Term) -> String {
    let axes = term_axes(term);
    (0..axes)
        .map(|i| term[i].to_string())
        .collect::<Vec<_>>()
        .join(",")
}
pub(crate) fn terms_from_json(value: &Value) -> Result<MultiPoly> {
    let map = value.as_object().context("展开表应为对象")?;
    let mut terms = Vec::with_capacity(map.len());
    for (key, coeff) in map {
        terms.push((parse_term_key(key)?, parse_i128_field(coeff, "展开系数")?));
    }
    Ok(MultiPoly::from_terms(&terms))
}
pub(crate) fn term_from_json(value: &Value) -> Result<Term> {
    let array = value.as_array().context("项应为指数数组")?;
    if array.len() > VAR_COUNT {
        bail!("指数数组最多 {VAR_COUNT} 个数，收到 {}", array.len());
    }
    let mut term: Term = [0; VAR_COUNT];
    for (slot, item) in term.iter_mut().zip(array) {
        let number = item.as_u64().context("指数应为非负整数")?;
        *slot = u16::try_from(number).context("指数超出 u16")?;
    }
    Ok(term)
}
fn parse_term_key(key: &str) -> Result<Term> {
    let parts: Vec<&str> = key.split(',').collect();
    if parts.len() > VAR_COUNT {
        bail!("指数 key {key:?} 应形如 \"a,b,c\"，最多 {VAR_COUNT} 个");
    }
    let mut term: Term = [0; VAR_COUNT];
    for (slot, part) in term.iter_mut().zip(&parts) {
        *slot = part
            .parse::<u16>()
            .with_context(|| format!("指数 key {key:?} 不是合法指数"))?;
    }
    Ok(term)
}
pub(crate) fn parse_i128_field(value: &Value, name: &str) -> Result<i128> {
    let text = value
        .as_str()
        .with_context(|| format!("{name} 应为十进制字符串"))?;
    text.parse::<i128>()
        .with_context(|| format!("{name} 无法解析为 i128：{text:?}"))
}
