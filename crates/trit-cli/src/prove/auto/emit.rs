//! 自动流水线的两种中间结论：预筛直接收口，或降级成「模 `n` 下证成」。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::fmt_term;

use super::super::modn::{self, ModJudged, ModVerdict};
use super::super::{ProveArgs, base_json, emit};

/// 模 `n` 预筛的结果渲染。`route` 恒为 `auto`，好让读 JSON 的人知道这是流水线，
/// 不是用户点名要的 `--mod-n`。
pub(crate) fn emit_screened(
    judged: &ModJudged,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    match &judged.verdict {
        ModVerdict::Refuted { term, lhs, rhs } => {
            let mut json = base_json("modn", left, right, None);
            json["field"] = json!({
                "ring": format!("Z/{}Z", judged.modulus),
                "modulus": judged.modulus,
                "vars": &judged.vars,
            });
            json["degree_bound"] = json!(judged.need);
            json["verdict"] = json!("refuted");
            json["strength"] = json!("integer");
            json["route"] = json!("auto");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "modulus": judged.modulus,
                "term": term,
                "lhs": lhs,
                "rhs": rhs,
            });
            let mut text = String::new();
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{} 模展开（自动流水线预筛）", judged.ring);
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {lhs}，右 = {rhs}",
                fmt_term(term)
            );
            let _ = writeln!(
                text,
                "  强度：整数上一定不等（模 {} 下不等 ⇒ 整数上不等）",
                judged.modulus
            );
            emit(&json, &text, opts)?;
            std::process::exit(2)
        }
        ModVerdict::Unknown(reason) => {
            let mut json = base_json("modn", left, right, None);
            json["field"] = json!({
                "ring": format!("Z/{}Z", judged.modulus),
                "modulus": judged.modulus,
                "vars": &judged.vars,
            });
            json["verdict"] = json!("unknown");
            json["reason"] = json!({"kind": "mod-expansion", "detail": reason.to_string()});
            let mut text = String::new();
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{} 模展开（自动流水线预筛）", judged.ring);
            let _ = writeln!(text, "  原因：{reason}");
            emit(&json, &text, opts)?;
            std::process::exit(1)
        }
        ModVerdict::Proven | ModVerdict::OverBudget { .. } => Ok(()),
    }
}

/// 降级结论：模 `n` 下证成，但整数上没确认。`reason` 说明整数路为什么没走完。
pub(crate) fn emit_degraded(
    screened: &ModJudged,
    reason: &str,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    let lhs = screened.lhs.as_ref().expect("预筛证成时必有展开式");
    let rhs = screened.rhs.as_ref().expect("预筛证成时必有展开式");
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", screened.modulus),
        "modulus": screened.modulus,
        "vars": &screened.vars,
    });
    json["degree_bound"] = json!(screened.need);
    json["verdict"] = json!("proven");
    json["strength"] = json!("modn");
    json["route"] = json!("auto");
    json["certificate"] = json!({
        "kind": "modn-expansion",
        "modulus": screened.modulus,
        "form": if screened.rational { "cross" } else { "direct" },
        "coeff_order": "low-to-high",
        "lhs": modn::terms_json(lhs),
        "rhs": modn::terms_json(rhs),
    });
    let mut text = String::new();
    let _ = writeln!(text, "模 n 下证成：{left} ≡ {right}");
    let _ = writeln!(
        text,
        "  后端：{} 模展开（自动流水线：预筛通过，整数路径未完成）",
        screened.ring
    );
    let _ = writeln!(text, "  展开：{}", modn::describe(lhs));
    let _ = writeln!(text, "  整数路径：{reason}");
    let _ = writeln!(
        text,
        "  强度：模 {} 下相等，不是整数恒等——只有反例方向可采信",
        screened.modulus
    );
    let _ = writeln!(text, "  证书：可复核（kind=modn-expansion）");
    emit(&json, &text, opts)?;
    Ok(())
}
