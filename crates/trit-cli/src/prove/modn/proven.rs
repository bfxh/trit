//! `--mod-n` 证成时的渲染：展开表、强度说明与证书。

use std::fmt::Write as _;

use super::super::base_json;
use super::{ModJudged, describe, terms_json};
use anyhow::{Context, Result};
use serde_json::{Value, json};

pub(super) fn render(left: &str, right: &str, judged: &ModJudged) -> Result<(Value, String)> {
    let lhs = judged.lhs.as_ref().context("证成时缺少展开式")?;
    let rhs = judged.rhs.as_ref().context("证成时缺少展开式")?;
    let form = ["模展开", "有理式（交叉相乘）"][judged.rational as usize];
    let backend = format!("{} {form}", judged.ring);
    let bound = judged.wide;
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", judged.modulus),
        "modulus": judged.modulus,
        "vars": &judged.vars,
    });
    json["degree_bound"] = json!(judged.need);
    json["verdict"] = json!("proven");
    json["strength"] = json!(if bound.is_some() { "integer" } else { "modn" });
    json["certificate"] = json!({
        "kind": "modn-expansion",
        "modulus": judged.modulus,
        "form": if judged.rational { "cross" } else { "direct" },
        "coeff_order": "low-to-high",
        "integer_bound": bound,
        "lhs": terms_json(lhs),
        "rhs": terms_json(rhs),
    });
    let mut text = String::new();
    let _ = writeln!(text, "证成：{left} ≡ {right}");
    let _ = writeln!(text, "  后端：{backend}");
    let label = ["展开", "交叉相乘后"][judged.rational as usize];
    let _ = writeln!(text, "  {label}：{}", describe(lhs));
    let note = match bound {
        Some(bound) => format!(
            "  系数界：{bound} < 模 {}，所以这就是整数恒等",
            judged.modulus
        ),
        None => format!(
            "  注意：模 {} 下相等，不是整数恒等——反例方向才可采信",
            judged.modulus
        ),
    };
    let _ = writeln!(text, "{note}");
    let _ = writeln!(text, "  证书：可复核（kind=modn-expansion）");
    Ok((json, text))
}
