//! `--mod-n` 的输出：文本与 JSON 一起生成，证成时把展开表写进证书。
use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::fmt_term;

use super::super::{ProveArgs, base_json, emit};
use super::{ModVerdict, judge};

pub(crate) fn run_mod(left: &str, right: &str, moduli: &[u64], opts: &ProveArgs) -> Result<()> {
    if moduli.len() > 1 {
        return super::multi::run(left, right, moduli, opts);
    }
    let modulus = moduli[0];
    let judged = judge(left, right, modulus, Some(opts.limits.max_terms))?;
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", judged.modulus),
        "modulus": judged.modulus,
        "vars": &judged.vars,
    });
    json["degree_bound"] = json!(judged.need);

    let mut text = String::new();
    let code = match &judged.verdict {
        ModVerdict::Proven => {
            let (full, body) = super::proven::render(left, right, &judged, opts)?;
            json = full;
            text = body;
            0
        }
        ModVerdict::Refuted { term, lhs, rhs } => {
            let form = ["模展开", "有理式（交叉相乘）"][judged.rational as usize];
            let backend = format!("{} {form}", judged.ring);
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{backend}");
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {lhs}，右 = {rhs}",
                fmt_term(term)
            );
            let _ = writeln!(
                text,
                "  注意：模 {} 下不等，整数上一定不等——这个方向可以直接采信",
                judged.modulus
            );
            json["verdict"] = json!("refuted");
            json["strength"] = json!("integer");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "modulus": judged.modulus,
                "term": term,
                "lhs": lhs,
                "rhs": rhs,
            });
            2
        }
        ModVerdict::Unknown(_) | ModVerdict::OverBudget { .. } => {
            let (full, body) = super::fail::render(&judged, left, right);
            json = full;
            text = body;
            1
        }
    };

    emit(&json, &text, opts)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}
