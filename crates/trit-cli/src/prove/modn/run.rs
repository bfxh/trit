//! `--mod-n` 的输出：文本与 JSON 一起生成，证成时把展开表写进证书。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::fmt_term;

use super::super::{ProveArgs, base_json, emit};
use super::{ModVerdict, judge};

pub(crate) fn run_mod(left: &str, right: &str, modulus: u64, opts: &ProveArgs) -> Result<()> {
    let judged = judge(left, right, modulus)?;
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
            let (full, body) = super::proven::render(left, right, &judged)?;
            json = full;
            text = body;
            0
        }
        ModVerdict::Refuted { term, lhs, rhs } => {
            let backend = if judged.rational {
                format!("{} 有理式（交叉相乘）", judged.ring)
            } else {
                format!("{} 模展开", judged.ring)
            };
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
        ModVerdict::Unknown(reason) => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{} 模展开", judged.ring);
            let _ = writeln!(text, "  原因：{reason}");
            let hint = match reason {
                trit_mdd::ModError::BadModulus(_) => "模数必须 ≥ 2",
                _ => "降低指数或项数；换更大的模数不解决溢出",
            };
            let _ = writeln!(text, "  提示：{hint}");
            json["verdict"] = json!("unknown");
            json["reason"] = json!({"kind": "mod-expansion", "detail": reason.to_string()});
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
