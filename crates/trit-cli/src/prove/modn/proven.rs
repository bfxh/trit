//! `--mod-n` 证成时的渲染：展开表、强度说明与证书。

use std::fmt::Write as _;

use anyhow::{Context, Result};
use serde_json::{Value, json};

use super::super::base_json;
use super::{ModJudged, describe, terms_json};

pub(super) fn render(left: &str, right: &str, judged: &ModJudged) -> Result<(Value, String)> {
    let lhs = judged.lhs.as_ref().context("证成时缺少展开式")?;
    let rhs = judged.rhs.as_ref().context("证成时缺少展开式")?;
    let backend = if judged.rational {
        format!("{} 有理式（交叉相乘）", judged.ring)
    } else {
        format!("{} 模展开", judged.ring)
    };
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", judged.modulus),
        "modulus": judged.modulus,
        "vars": &judged.vars,
    });
    json["degree_bound"] = json!(judged.need);
    json["verdict"] = json!("proven");
    json["strength"] = json!("modn");
    json["certificate"] = json!({
        "kind": "modn-expansion",
        "modulus": judged.modulus,
        "form": if judged.rational { "cross" } else { "direct" },
        "coeff_order": "low-to-high",
        "lhs": terms_json(lhs),
        "rhs": terms_json(rhs),
    });
    let mut text = String::new();
    let _ = writeln!(text, "证成：{left} ≡ {right}");
    let _ = writeln!(text, "  后端：{backend}");
    let label = if judged.rational {
        "交叉相乘后"
    } else {
        "展开"
    };
    let _ = writeln!(text, "  {label}：{}", describe(lhs));
    let _ = writeln!(
        text,
        "  注意：模 {} 下相等，不是整数恒等——反例方向才可采信",
        judged.modulus
    );
    let _ = writeln!(text, "  证书：可复核（kind=modn-expansion）");
    Ok((json, text))
}
