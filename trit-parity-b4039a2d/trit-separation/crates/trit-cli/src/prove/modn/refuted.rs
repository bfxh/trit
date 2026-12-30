//! 模 `n` 证伪时落的两个键：两张展开表与一条反例。
//!
//! `--mod-n` 与自动流水线的预筛共用这一份形状，免得两条路各写一份、其中一条忘落表。
//! 摘要模式在这里不适用：证伪靠的就是逐项比对，一侧只剩摘要就没法复核，所以表恒为完整
//! 形态；`form` 与证成证书同一个取值（分母为 1 时 `direct` 与 `cross` 的展开本来相同）。

use serde_json::{Value, json};

use super::{ModJudged, ModVerdict, cert_build};

/// 证伪证书：`modn-expansion` + 交叉相乘后两侧的完整表。
pub(crate) fn certificate(judged: &ModJudged) -> Value {
    let ModVerdict::Refuted { .. } = &judged.verdict else {
        unreachable!("只在证伪分支调用")
    };
    let (lhs, rhs) = match (&judged.lhs, &judged.rhs) {
        (Some(lhs), Some(rhs)) => (lhs, rhs),
        _ => unreachable!("证伪必定带着两侧展开"),
    };
    let form = if judged.rational { "cross" } else { "direct" };
    cert_build::expansion(judged.modulus, form, lhs, Some(rhs), false)
}

/// 反例：点名的项与两侧系数（按模数取过模，天然落在 `[0, n)`）。
pub(crate) fn counterexample(judged: &ModJudged) -> Value {
    let ModVerdict::Refuted { term, lhs, rhs } = &judged.verdict else {
        unreachable!("只在证伪分支调用")
    };
    json!({
        "kind": "coefficient-mismatch",
        "modulus": judged.modulus,
        "term": term,
        "lhs": lhs,
        "rhs": rhs,
    })
}
