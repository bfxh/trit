//! `--mod-n` 判不了时的渲染：展开溢出、模数非法、项数超预算。

use std::fmt::Write as _;

use serde_json::{Value, json};

use super::super::base_json;
use super::{ModJudged, ModVerdict};

/// `run_mod` 的「判不了」分支：返回要合并进 JSON 的字段与正文。
pub(super) fn render(judged: &ModJudged, left: &str, right: &str) -> (Value, String) {
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", judged.modulus),
        "modulus": judged.modulus,
        "vars": &judged.vars,
    });
    json["degree_bound"] = json!(judged.need);
    json["verdict"] = json!("unknown");
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：{} 模展开", judged.ring);
    match &judged.verdict {
        ModVerdict::OverBudget { terms, limit } => {
            let _ = writeln!(
                text,
                "  原因：预估展开 {terms} 项，超过 --max-terms {limit}"
            );
            let _ = writeln!(
                text,
                "  提示：调大 --max-terms，或改用 --int（结论更强，但可能溢出）"
            );
            json["reason"] = json!({
                "kind": "over-budget",
                "terms": terms,
                "limit": limit,
            });
        }
        ModVerdict::Unknown(reason) => {
            let hint = match reason {
                trit_mdd::ModError::BadModulus(_) => "模数必须 ≥ 2",
                _ => "降低指数或项数；换更大的模数不解决溢出",
            };
            let _ = writeln!(text, "  原因：{reason}");
            let _ = writeln!(text, "  提示：{hint}");
            json["reason"] = json!({"kind": "mod-expansion", "detail": reason.to_string()});
        }
        ModVerdict::Proven | ModVerdict::Refuted { .. } => {}
    }
    (json, text)
}
