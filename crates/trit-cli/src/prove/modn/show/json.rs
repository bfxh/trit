//! 证书里的项表形态：`[term, coeff]` 的数组，指数向量只写到最后一个非零位，系数按 6 bit 编码。

use serde_json::{Value, json};
use trit_mdd::{ModPoly, Term};

/// `(x+y+z)^114` 里有 5 个轴根本用不到，满写就是每项多 10 个字节；复核侧按缺位补零。
pub(crate) fn terms_json(poly: &ModPoly) -> Value {
    let mut rows = Vec::new();
    for (term, coeff) in poly.terms() {
        rows.push(json!([trim(term), super::super::b64::encode(*coeff)]));
    }
    Value::Array(rows)
}

fn trim(term: &Term) -> &[u16] {
    let end = term.iter().rposition(|&exp| exp != 0).map_or(0, |i| i + 1);
    &term[..end]
}
