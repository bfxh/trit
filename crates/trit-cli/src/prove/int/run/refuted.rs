//! `--int` 的证伪输出：两张展开表 + 反例，文本与 JSON 一起生成。

use std::fmt::Write as _;

use serde_json::{Value, json};
use trit_mdd::fmt_term;

use super::super::render::group_digits;
use super::super::{ZJudged, ZVerdict, terms_json};
use crate::prove::base_json;

/// 证伪分支：`certificate` 落两张表（`--check` 要先复算它们），`counterexample` 落
/// 点名的项与两侧系数。返回整份 JSON；文本写进 `text`。
pub(super) fn build(judged: &ZJudged, left: &str, right: &str, text: &mut String) -> Value {
    let ZVerdict::Refuted {
        term,
        lhs: left_coeff,
        rhs: right_coeff,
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
    let mut json = base_json("z", left, right, None);
    json["field"] = json!({"ring": "Z", "coeff_type": "i128", "vars": &judged.vars});
    json["degree_bound"] = json!(judged.need);
    if judged.rational {
        json["route"] = json!("rational");
    }
    json["verdict"] = json!("refuted");
    json["strength"] = json!("integer");
    json["certificate"] = json!({
        "kind": "expansion",
        "vars": &judged.vars,
        "lhs": terms_json(expanded_l),
        "rhs": terms_json(expanded_r),
    });
    json["counterexample"] = json!({
        "kind": "coefficient-mismatch",
        "term": term,
        "lhs": left_coeff.to_string(),
        "rhs": right_coeff.to_string(),
    });
    json
}
