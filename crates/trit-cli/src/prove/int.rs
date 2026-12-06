//! `prove` 的 `Z[x,y,z]` 后端：整数展开、逐项比较、证书复核。
//!
//! 与另两个后端的差别不只是算法，还有**语义强度**：`Z` 上成立蕴含每个有限域上都成立。
//! 除法也只在这里有意义：`a/b ≡ c/d` 归约成 `a*d ≡ c*b`，证的是**有理函数**恒等，
//! 不保证两侧在分母为零的点上有定义。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::json;
use trit_mdd::{IntVerdict, MultiPoly, Var, fmt_term, prove_int_identity, variables};

use super::source::parse_source;
use super::{ProveArgs, base_json, emit};
pub(crate) use cert::{parse_i128_field, term_from_json, terms_from_json, terms_json};
use rat::is_one;
pub(crate) use rat::{mul, to_rat};
use render::{fmt_multipoly, group_digits};

mod cert;
mod rat;
mod render;

/// 一次整数判定的全部中间结果。`auto` 复用它，不重复解析与交叉相乘。
pub(super) struct ZJudged {
    pub(super) rational: bool,
    pub(super) need: usize,
    pub(super) vars: Vec<&'static str>,
    pub(super) ring: String,
    pub(super) verdict: IntVerdict,
}

pub(super) fn judge(left: &str, right: &str) -> Result<ZJudged> {
    let lhs = to_rat(&parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?);
    let rhs = to_rat(&parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?);
    // 分母恒为零的式子没有定义。这一步必须在交叉相乘之前：否则两侧都乘成零，
    // 任何东西都会被「证成」。
    for (side, den) in [("左侧", &lhs.den), ("右侧", &rhs.den)] {
        match den.eval() {
            Ok(poly) if poly.is_zero() => bail!("{side}的分母恒为零，这个式子没有定义"),
            Ok(_) => {}
            Err(reason) => bail!("{side}的分母展开溢出：{reason}"),
        }
    }
    let rational = !is_one(&lhs.den) || !is_one(&rhs.den);
    let cross_l = mul(lhs.num, rhs.den);
    let cross_r = mul(rhs.num, lhs.den);
    let need = cross_l.degree_bound().max(cross_r.degree_bound());
    let vars: Vec<&'static str> = {
        let mut all = variables(&cross_l);
        for var in variables(&cross_r) {
            if !all.contains(&var) {
                all.push(var);
            }
        }
        all.sort();
        all.into_iter().map(Var::name).collect()
    };
    let ring = format!("Z[{}]", vars.join(","));
    let verdict = prove_int_identity(&cross_l, &cross_r);
    Ok(ZJudged {
        rational,
        need,
        vars,
        ring,
        verdict,
    })
}

pub(super) fn run_int(left: &str, right: &str, opts: &ProveArgs) -> Result<()> {
    let judged = judge(left, right)?;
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
        IntVerdict::Proven { expanded } => {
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
        IntVerdict::Refuted {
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
        IntVerdict::Unknown { reason } => {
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
    };

    emit(&json, &text, opts)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}

/// 展开式的可读摘要：小题全列，大题的项数/次数只报规模。
pub(super) fn describe_int(poly: &MultiPoly) -> String {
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
