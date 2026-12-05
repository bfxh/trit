//! `prove` 的 `Z[x,y,z]` 后端：整数展开、逐项比较、证书复核。
//!
//! 与另两个后端的差别不只是算法，还有**语义强度**：`Z` 上成立蕴含每个有限域上都成立。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::{Map, Value, json};
use trit_mdd::{
    IntExpr, IntVerdict, MultiPoly, Term, Var, fmt_term, prove_int_identity, variables,
};

use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit, report};
use crate::output::Format;
use render::{fmt_multipoly, group_digits};

mod render;

/// `Z[x,y,z]`：系数原样保留，不做任何归一。
pub(super) fn to_int(expr: &PExpr) -> Result<IntExpr> {
    match expr {
        PExpr::Const(value) => Ok(IntExpr::constant(i128::from(*value))),
        PExpr::Var(var) => Ok(IntExpr::Var(*var)),
        PExpr::Add(a, b) => Ok(IntExpr::plus(to_int(a)?, to_int(b)?)),
        PExpr::Sub(a, b) => Ok(IntExpr::minus(to_int(a)?, to_int(b)?)),
        PExpr::Mul(a, b) => Ok(IntExpr::times(to_int(a)?, to_int(b)?)),
        PExpr::Pow(base, exp) => Ok(IntExpr::pow(to_int(base)?, *exp as usize)),
        PExpr::Neg(inner) => Ok(IntExpr::Neg(Box::new(to_int(inner)?))),
    }
}

pub(super) fn run_int(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let lhs = to_int(&parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?)?;
    let rhs = to_int(&parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?)?;
    let need = lhs.degree_bound().max(rhs.degree_bound());
    let vars: Vec<&str> = {
        let mut all = variables(&lhs);
        for var in variables(&rhs) {
            if !all.contains(&var) {
                all.push(var);
            }
        }
        all.sort();
        all.into_iter().map(Var::name).collect()
    };
    let ring = format!("Z[{}]", vars.join(","));

    let mut json = base_json("z", left, right, None);
    json["field"] = json!({"ring": "Z", "coeff_type": "i128", "vars": vars});
    json["degree_bound"] = json!(need);
    let mut text = String::new();
    let code = match prove_int_identity(&lhs, &rhs) {
        IntVerdict::Proven { expanded } => {
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(text, "  后端：{ring} 整数展开");
            let _ = writeln!(text, "  展开：{}", describe_int(&expanded));
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("proven");
            json["certificate"] = json!({
                "kind": "expansion",
                "vars": vars,
                "lhs": terms_json(&expanded),
                "rhs": terms_json(&expanded),
            });
            0
        }
        IntVerdict::Refuted {
            term,
            lhs: left_coeff,
            rhs: right_coeff,
        } => {
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{ring} 整数展开");
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {}，右 = {}",
                fmt_term(&term),
                group_digits(left_coeff),
                group_digits(right_coeff)
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("refuted");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "term": term,
                "lhs": left_coeff.to_string(),
                "rhs": right_coeff.to_string(),
            });
            2
        }
        IntVerdict::Unknown { reason } => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{ring} 整数展开");
            let _ = writeln!(text, "  原因：{reason}");
            let _ = writeln!(
                text,
                "  提示：缩小规模，或改用有限域后端（--gf2 / 默认 GF(3)）——那里的结论更弱"
            );
            json["verdict"] = json!("unknown");
            json["reason"] = json!({
                "kind": "overflow",
                "detail": reason.to_string(),
                "term": reason.term,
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
fn describe_int(poly: &MultiPoly) -> String {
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

/// `--check` 的 `Z` 分支：重算两侧，逐项比对证书里的展开表。
pub(super) fn check_z(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
    format: Format,
) -> Result<()> {
    let lhs = to_int(&parse_source(lhs_src)?)?;
    let rhs = to_int(&parse_source(rhs_src)?)?;
    let recomputed_lhs = lhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算左侧时{reason}"))?;
    let recomputed_rhs = rhs
        .eval()
        .map_err(|reason| anyhow::anyhow!("复算右侧时{reason}"))?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            if certificate["kind"].as_str() != Some("expansion") {
                bail!(
                    "证书种类应为 expansion，收到 {:?}",
                    certificate["kind"].as_str()
                );
            }
            let recorded_lhs = terms_from_json(&certificate["lhs"])?;
            let recorded_rhs = terms_from_json(&certificate["rhs"])?;
            if recomputed_lhs != recorded_lhs {
                bail!("证书里的左侧展开表与复算结果不一致");
            }
            if recomputed_rhs != recorded_rhs {
                bail!("证书里的右侧展开表与复算结果不一致");
            }
            if recomputed_lhs != recomputed_rhs {
                bail!("证书声称证成，但两侧展开并不相等");
            }
            Ok("proven")
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let term = term_from_json(&counterexample["term"])?;
            let recorded_lhs = parse_i128_field(&counterexample["lhs"], "反例 lhs")?;
            let recorded_rhs = parse_i128_field(&counterexample["rhs"], "反例 rhs")?;
            match recomputed_lhs.first_difference(&recomputed_rhs) {
                Some((actual, l, r))
                    if actual == term && l == recorded_lhs && r == recorded_rhs => {}
                _ => bail!("证书里的反例与复算结果不一致"),
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "z", format)
}

// ------------------------------------------------------------------ 序列化

/// `i128` 超出 `serde_json` 的整数表示范围，证书里一律写成十进制字符串；
/// 指数向量压成 `"a,b,c"` 当 key。
fn terms_json(poly: &MultiPoly) -> Value {
    let mut map = Map::new();
    for (&term, &coeff) in poly.terms() {
        map.insert(term_key(&term), json!(coeff.to_string()));
    }
    Value::Object(map)
}

fn term_key(term: &Term) -> String {
    format!("{},{},{}", term[0], term[1], term[2])
}

fn terms_from_json(value: &Value) -> Result<MultiPoly> {
    let map = value.as_object().context("展开表应为对象")?;
    let mut terms = Vec::with_capacity(map.len());
    for (key, coeff) in map {
        terms.push((parse_term_key(key)?, parse_i128_field(coeff, "展开系数")?));
    }
    Ok(MultiPoly::from_terms(&terms))
}

fn term_from_json(value: &Value) -> Result<Term> {
    let array = value.as_array().context("项应为指数数组")?;
    if array.len() != 3 {
        bail!("指数数组长度必须是 3，收到 {}", array.len());
    }
    let mut term: Term = [0; 3];
    for (slot, item) in term.iter_mut().zip(array) {
        let number = item.as_u64().context("指数应为非负整数")?;
        *slot = u16::try_from(number).context("指数超出 u16")?;
    }
    Ok(term)
}

fn parse_term_key(key: &str) -> Result<Term> {
    let parts: Vec<&str> = key.split(',').collect();
    if parts.len() != 3 {
        bail!("指数 key {key:?} 应形如 \"a,b,c\"");
    }
    let mut term: Term = [0; 3];
    for (slot, part) in term.iter_mut().zip(&parts) {
        *slot = part
            .parse::<u16>()
            .with_context(|| format!("指数 key {key:?} 不是合法指数"))?;
    }
    Ok(term)
}

fn parse_i128_field(value: &Value, name: &str) -> Result<i128> {
    let text = value
        .as_str()
        .with_context(|| format!("{name} 应为十进制字符串"))?;
    text.parse::<i128>()
        .with_context(|| format!("{name} 无法解析为 i128：{text:?}"))
}
