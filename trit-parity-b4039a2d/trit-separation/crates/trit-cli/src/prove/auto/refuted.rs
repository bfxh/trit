//! 自动流水线的整数证伪输出：两张展开表 + 反例。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;
use trit_mdd::fmt_term;

use super::super::int::{ZJudged, ZVerdict};
use super::super::{ProveArgs, base_json, emit};

/// 证伪分支：`certificate` 落两张表，`counterexample` 落点名的项与两侧系数。
pub(super) fn run(judged: &ZJudged, left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let ZVerdict::Refuted {
        term,
        lhs,
        rhs,
        left: expanded_l,
        right: expanded_r,
    } = &judged.verdict
    else {
        unreachable!("只在证伪分支调用")
    };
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
    json["certificate"] = json!({
        "kind": "expansion",
        "vars": &judged.vars,
        "lhs": super::int::terms_json(expanded_l),
        "rhs": super::int::terms_json(expanded_r),
    });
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
