//! `--int` 的输出：文本与 JSON 一起生成，证成时把展开表写进证书。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::{MultiPoly, fmt_term};

use super::render::{fmt_multipoly, group_digits};
use super::{ZVerdict, judge, terms_json};
use crate::prove::{ProveArgs, base_json, emit};

pub(crate) fn run_int(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let judged = judge(left, right, opts.limits.max_terms)?;
    let backend = if judged.rational {
        format!("{} 有理式（交叉相乘）", judged.ring)
    } else {
        format!("{} 整数展开", judged.ring)
    };

    let mut json = base_json("z", left, right, None);
    json["field"] = json!({"ring": "Z", "coeff_type": "i128", "vars": &judged.vars});
    json["degree_bound"] = json!(judged.need);
    if judged.rational {
        json["route"] = json!("rational");
    }
    let mut text = String::new();
    let code = match &judged.verdict {
        ZVerdict::Proven { expanded } => {
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(text, "  后端：{backend}");
            let label = if judged.rational {
                "交叉相乘后"
            } else {
                "展开"
            };
            let _ = writeln!(text, "  {label}：{}", describe_int(expanded));
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("proven");
            json["strength"] = json!("integer");
            json["certificate"] = json!({
                "kind": "expansion",
                "vars": &judged.vars,
                "lhs": terms_json(expanded),
                "rhs": terms_json(expanded),
            });
            0
        }
        ZVerdict::Refuted {
            term,
            lhs: left_coeff,
            rhs: right_coeff,
        } => {
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{backend}");
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {}，右 = {}",
                fmt_term(term),
                group_digits(*left_coeff),
                group_digits(*right_coeff)
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("refuted");
            json["strength"] = json!("integer");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "term": term,
                "lhs": left_coeff.to_string(),
                "rhs": right_coeff.to_string(),
            });
            2
        }
        ZVerdict::Unknown(reason) => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{backend}");
            let _ = writeln!(text, "  原因：{reason}");
            let _ = writeln!(
                text,
                "  提示：缩小规模，或改用 --mod-n（模展开不溢出）——结论更弱，但反例仍可采信"
            );
            json["verdict"] = json!("unknown");
            json["reason"] = json!({
                "kind": "overflow",
                "detail": reason.to_string(),
                "term": reason.term,
            });
            1
        }
        ZVerdict::OverBudget { terms, limit } => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{backend}");
            let _ = writeln!(
                text,
                "  原因：预估展开 {terms} 项，超过 --max-terms {limit}"
            );
            let _ = writeln!(
                text,
                "  提示：调大 --max-terms，或改用 --mod-n（模展开不溢出）——结论更弱，但反例仍可采信"
            );
            json["verdict"] = json!("unknown");
            json["reason"] = json!({
                "kind": "term-budget",
                "estimated": terms,
                "limit": limit,
            });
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

/// 展开式的可读摘要：小题全列，大题的项数/次数只报规模。
pub(crate) fn describe_int(poly: &MultiPoly) -> String {
    let degree = poly.total_degree().unwrap_or(0);
    if poly.term_count() <= 8 {
        format!(
            "{}（{} 项，总次数 {degree}）",
            fmt_multipoly(poly),
            poly.term_count()
        )
    } else {
        format!("共 {} 项，总次数 {degree}", poly.term_count())
    }
}
