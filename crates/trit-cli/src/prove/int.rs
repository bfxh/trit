//! `prove` 的 `Z[x]` 后端：整数展开、逐系数比较、证书复核。
//!
//! 这一层和其他两个后端的差别不只是算法，还有**语义强度**：`Z[x]` 上成立蕴含
//! 每个有限域上都成立，反之不成立。所以它的输出文案与提示也单独一套。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};
use trit_mdd::{IntExpr, IntPoly, IntVerdict, prove_int_identity};

use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit, report};
use crate::output::Format;

/// `Z[x]`：系数原样保留，不做任何归一。
pub(super) fn to_int(expr: &PExpr) -> Result<IntExpr> {
    match expr {
        PExpr::Const(value) => Ok(IntExpr::constant(i128::from(*value))),
        PExpr::X => Ok(IntExpr::X),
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

    let mut json = base_json("z", left, right, None);
    json["field"] = json!({"ring": "Z", "coeff_type": "i128"});
    json["degree_bound"] = json!(need);
    let mut text = String::new();
    let code = match prove_int_identity(&lhs, &rhs) {
        IntVerdict::Proven { expanded } => {
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(text, "  后端：Z[x] 整数展开");
            let _ = writeln!(text, "  展开：{}", describe_int(&expanded));
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("proven");
            json["certificate"] = json!({
                "kind": "expansion",
                "coeff_order": "low-to-high",
                "lhs": int_coeffs_json(expanded.coeffs()),
                "rhs": int_coeffs_json(expanded.coeffs()),
            });
            0
        }
        IntVerdict::Refuted {
            degree,
            lhs: left_coeff,
            rhs: right_coeff,
        } => {
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：Z[x] 整数展开");
            let _ = writeln!(
                text,
                "  反例：x^{degree} 的系数 左 = {}，右 = {}",
                group_digits(left_coeff),
                group_digits(right_coeff)
            );
            let _ = writeln!(text, "  证书：可复核（自检通过）");
            json["verdict"] = json!("refuted");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "degree": degree,
                "lhs": left_coeff.to_string(),
                "rhs": right_coeff.to_string(),
            });
            2
        }
        IntVerdict::Unknown { reason } => {
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：Z[x] 整数展开");
            let _ = writeln!(text, "  原因：{reason}");
            let _ = writeln!(
                text,
                "  提示：缩小规模，或改用有限域后端（--gf2 / 默认 GF(3)）——那里的结论更弱"
            );
            json["verdict"] = json!("unknown");
            json["reason"] = json!({
                "kind": "overflow",
                "detail": reason.to_string(),
                "degree": reason.degree,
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
fn describe_int(poly: &IntPoly) -> String {
    let degree = poly.degree().unwrap_or(0);
    if poly.len() <= 8 {
        format!("{}（{} 项，次数 {degree}）", fmt_intpoly(poly), poly.len())
    } else {
        format!("共 {} 项，次数 {degree}", poly.len())
    }
}

/// `--check` 的 `Z[x]` 分支：重算两侧，逐项比对证书里的展开系数。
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
            let recorded_lhs = int_coeffs_from_json(&certificate["lhs"])?;
            let recorded_rhs = int_coeffs_from_json(&certificate["rhs"])?;
            if recomputed_lhs.coeffs() != recorded_lhs.as_slice() {
                bail!("证书里的左侧展开系数与复算结果不一致");
            }
            if recomputed_rhs.coeffs() != recorded_rhs.as_slice() {
                bail!("证书里的右侧展开系数与复算结果不一致");
            }
            if recomputed_lhs != recomputed_rhs {
                bail!("证书声称证成，但两侧展开并不相等");
            }
            Ok("proven")
        }
        "refuted" => {
            let counterexample = &value["counterexample"];
            let degree = counterexample["degree"]
                .as_u64()
                .context("反例缺少 degree")? as usize;
            let recorded_lhs = parse_i128_field(&counterexample["lhs"], "反例 lhs")?;
            let recorded_rhs = parse_i128_field(&counterexample["rhs"], "反例 rhs")?;
            match recomputed_lhs.first_difference(&recomputed_rhs) {
                Some((actual, l, r))
                    if actual == degree && l == recorded_lhs && r == recorded_rhs => {}
                _ => bail!("证书里的反例与复算结果不一致"),
            }
            Ok("refuted")
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "z", format)
}

// -------------------------------------------------------------------- 渲染

/// `Z[x]` 的展开式。大系数按三位分组，否则 39 位的二项式系数没法看。
fn fmt_intpoly(poly: &IntPoly) -> String {
    if poly.is_zero() {
        return "0".to_string();
    }
    let mut out = String::new();
    for (degree, &coeff) in poly.coeffs().iter().enumerate().rev() {
        if coeff == 0 {
            continue;
        }
        let magnitude = coeff.unsigned_abs();
        let body = match degree {
            0 => group_unsigned(magnitude),
            1 if magnitude == 1 => "x".to_string(),
            1 => format!("{}*x", group_unsigned(magnitude)),
            _ if magnitude == 1 => format!("x^{degree}"),
            _ => format!("{}*x^{degree}", group_unsigned(magnitude)),
        };
        if out.is_empty() {
            if coeff < 0 {
                out.push('-');
            }
        } else {
            out.push_str(if coeff < 0 { " - " } else { " + " });
        }
        out.push_str(&body);
    }
    out
}

/// 带符号的十进制，三位分组。
fn group_digits(value: i128) -> String {
    let magnitude = group_unsigned(value.unsigned_abs());
    if value < 0 {
        format!("-{magnitude}")
    } else {
        magnitude
    }
}

fn group_unsigned(value: u128) -> String {
    let digits = value.to_string();
    let mut out = String::with_capacity(digits.len() + digits.len() / 3);
    for (index, ch) in digits.chars().enumerate() {
        if index > 0 && (digits.len() - index).is_multiple_of(3) {
            out.push(',');
        }
        out.push(ch);
    }
    out
}

// ------------------------------------------------------------------ 序列化

/// `i128` 超出 `serde_json` 的整数表示范围，证书里一律写成十进制字符串。
fn int_coeffs_json(coeffs: &[i128]) -> Value {
    Value::Array(
        coeffs
            .iter()
            .map(|coeff| json!(coeff.to_string()))
            .collect(),
    )
}

fn int_coeffs_from_json(value: &Value) -> Result<Vec<i128>> {
    let array = value.as_array().context("展开系数应为数组")?;
    array
        .iter()
        .map(|item| parse_i128_field(item, "展开系数"))
        .collect()
}

fn parse_i128_field(value: &Value, name: &str) -> Result<i128> {
    let text = value
        .as_str()
        .with_context(|| format!("{name} 应为十进制字符串"))?;
    text.parse::<i128>()
        .with_context(|| format!("{name} 无法解析为 i128：{text:?}"))
}
