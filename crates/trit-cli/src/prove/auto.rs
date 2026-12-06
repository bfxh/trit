//! 默认后端：先 `Z/nZ` 大模数预筛，相等再上 `Z[x]` 整数展开。
//!
//! 顺序不是随意的：`Z` 上成立蕴含 `Z/nZ` 上成立，所以模 `n` 下**不等**就是整数上
//! 一定不等，预筛给出的证伪可以直接采信；反过来，模 `n` 下相等说明不了整数恒等，
//! 必须再走一次整数展开才算数。整数展开溢出时结论降级为「模 `n` 下证成」，而不是丢掉。
//!
//! 预筛模数取 `2^61 - 1`：梅森素数，系数乘积落在 `u128` 内，漏判上界按 `d/p` 计。
//! 这个上界不是零，所以降级结论的措辞只能是「模 `n` 下相等」，不能写成「几乎确定」。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::{IntVerdict, fmt_term};

use super::int::{self, ZJudged};
use super::modn::{self, ModJudged, ModVerdict};
use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit};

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

/// 模 `n` 预筛的结果渲染。`route` 恒为 `auto`，好让读 JSON 的人知道这是流水线，
/// 不是用户点名要的 `--mod-n`。
fn emit_screened(judged: &ModJudged, left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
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
            json["degree_bound"] = json!(judged.need);
            json["verdict"] = json!("unknown");
            json["route"] = json!("auto");
            json["reason"] = json!({"kind": "mod-expansion", "detail": reason.to_string()});
            let mut text = String::new();
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{} 模展开（自动流水线预筛）", judged.ring);
            let _ = writeln!(text, "  原因：{reason}");
            let _ = writeln!(
                text,
                "  提示：预筛都装不下，整数展开只会更早溢出；缩小指数或项数"
            );
            emit(&json, &text, opts)?;
            std::process::exit(1)
        }
        ModVerdict::Proven => Ok(()),
    }
}

/// 整数判定的结果渲染。`degraded` 为真表示整数展开溢出、结论退回模 `n`。
fn emit_integer(
    judged: &ZJudged,
    screened: &ModJudged,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    match &judged.verdict {
        IntVerdict::Proven { expanded } => {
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
        IntVerdict::Refuted { term, lhs, rhs } => {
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
        IntVerdict::Unknown { reason } => {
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
                "coeff_order": "low-to-high",
                "lhs": modn::terms_json(lhs),
                "rhs": modn::terms_json(rhs),
            });
            let mut text = String::new();
            let _ = writeln!(text, "模 n 下证成：{left} ≡ {right}");
            let _ = writeln!(
                text,
                "  后端：{} 模展开（自动流水线：预筛通过，整数展开溢出）",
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
    }
}

pub(super) fn run_auto(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    if has_division(&parse_source(left)?) || has_division(&parse_source(right)?) {
        // 除法只有 `--int` 会处理；它溢出时没有更弱的后端可以退。
        return int::run_int(left, right, opts);
    }
    let screened = modn::judge(left, right, PRE_SCREEN)?;
    emit_screened(&screened, left, right, opts)?;
    let judged = int::judge(left, right)?;
    emit_integer(&judged, &screened, left, right, opts)
}
