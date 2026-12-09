//! 默认后端：赋值搜反例 → `Z/nZ` 大模数预筛 → `Z[x]` 整数展开。
//!
//! 顺序不是随意的。赋值反例最便宜，而且找到就是整数上的硬结论；模 `n` 下**不等**
//! 也蕴含整数上不等，所以预筛证伪可以直接采信；反过来，模 `n` 下相等说明不了整数恒等，
//! 必须再走一次整数展开。整数展开溢出或预估项数超过预算时，结论降级为「模 `n` 下证成」。
//!
//! 预筛模数取 `2^61 - 1`：梅森素数，系数乘积落在 `u128` 内，漏判上界按 `d/p` 计。
//! 这个上界不是零，所以降级结论的措辞只能是「模 `n` 下相等」，不能写成「几乎确定」。

use std::fmt::Write as _;

use anyhow::{Context, Result};
use serde_json::json;
use trit_mdd::fmt_term;

use super::int::{self, ZJudged, ZVerdict};
use super::modn::{self, ModJudged};
use super::source::parse_source;
use super::witness;
use super::{PExpr, ProveArgs, base_json, emit};
pub(super) use emit::{emit_degraded, emit_screened};

mod emit;
mod multi;
pub(crate) mod refuse;

/// 预筛模数，`2^61 - 1`。
pub(super) const PRE_SCREEN: u64 = (1 << 61) - 1;

fn has_division(expr: &PExpr) -> bool {
    match expr {
        PExpr::Div(..) => true,
        PExpr::Add(a, b) | PExpr::Sub(a, b) | PExpr::Mul(a, b) => {
            has_division(a) || has_division(b)
        }
        PExpr::Pow(a, _) | PExpr::Neg(a) => has_division(a),
        PExpr::Const(_) | PExpr::Var(_) => false,
    }
}

/// 整数判定的结果渲染。
fn emit_integer(
    judged: &ZJudged,
    screened: &ModJudged,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    match &judged.verdict {
        ZVerdict::Proven { expanded } => {
            let backend = if judged.rational {
                format!("{} 有理式（交叉相乘）", judged.ring)
            } else {
                format!("{} 整数展开", judged.ring)
            };
            let mut json = base_json("z", left, right, None);
            json["field"] = json!({"ring": "Z", "coeff_type": "i128", "vars": &judged.vars});
            json["degree_bound"] = json!(judged.need);
            json["verdict"] = json!("proven");
            json["strength"] = json!("integer");
            json["route"] = json!("auto");
            if judged.rational {
                json["route_detail"] = json!("rational");
            }
            json["certificate"] = json!({
                "kind": "expansion",
                "vars": &judged.vars,
                "lhs": int::terms_json(expanded),
                "rhs": int::terms_json(expanded),
            });
            super::cert_note::digest_ignored(opts);
            let mut text = String::new();
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(
                text,
                "  后端：{backend}（自动流水线：模 {} 预筛 → 整数展开）",
                screened.modulus
            );
            let label = if judged.rational {
                "交叉相乘后"
            } else {
                "展开"
            };
            let _ = writeln!(text, "  {label}：{}", int::describe_int(expanded));
            let _ = writeln!(text, "  强度：整数恒等");
            let _ = writeln!(text, "  证书：可复核（kind=expansion）");
            emit(&json, &text, opts)?;
            Ok(())
        }
        ZVerdict::Refuted { term, lhs, rhs } => {
            let backend = if judged.rational {
                format!("{} 有理式（交叉相乘）", judged.ring)
            } else {
                format!("{} 整数展开", judged.ring)
            };
            let mut json = base_json("z", left, right, None);
            json["field"] = json!({"ring": "Z", "coeff_type": "i128", "vars": &judged.vars});
            json["degree_bound"] = json!(judged.need);
            json["verdict"] = json!("refuted");
            json["strength"] = json!("integer");
            json["route"] = json!("auto");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "term": term,
                "lhs": lhs.to_string(),
                "rhs": rhs.to_string(),
            });
            let mut text = String::new();
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{backend}（自动流水线：预筛通过后整数展开）");
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {lhs}，右 = {rhs}",
                fmt_term(term)
            );
            let _ = writeln!(text, "  强度：整数上不等");
            let _ = writeln!(text, "  证书：可复核（kind=expansion）");
            emit(&json, &text, opts)?;
            std::process::exit(2)
        }
        ZVerdict::Unknown(reason) => {
            let reason = format!("整数展开溢出（{reason}）");
            if multi::try_promote(&reason, left, right, opts)? {
                return Ok(());
            }
            emit_degraded(screened, &reason, left, right, opts)
        }
        ZVerdict::OverBudget { terms, limit } => emit_degraded(
            screened,
            &format!("预估 {terms} 项，超过 --max-terms {limit}"),
            left,
            right,
            opts,
        ),
    }
}

pub(super) fn run_auto(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let lhs = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    if let Some(found) = witness::search(&lhs, &rhs, false) {
        return witness::emit_witness(&found, left, right, &lhs, &rhs, "auto", opts);
    }
    if has_division(&lhs) || has_division(&rhs) {
        return int::run_int(left, right, opts);
    }
    let terms = lhs.terms_upper().max(rhs.terms_upper());
    let work = lhs.pairings_upper().max(rhs.pairings_upper());
    refuse::guard(work, terms, left, right, opts)?;
    let screened = modn::judge(left, right, PRE_SCREEN, None)?;
    emit_screened(&screened, left, right, opts)?;
    if terms > opts.limits.max_terms {
        return emit_degraded(
            &screened,
            &format!(
                "预估 {terms} 项，超过 --max-terms {}",
                opts.limits.max_terms
            ),
            left,
            right,
            opts,
        );
    }
    let judged = int::judge(left, right, opts.limits.max_terms)?;
    emit_integer(&judged, &screened, left, right, opts)
}
