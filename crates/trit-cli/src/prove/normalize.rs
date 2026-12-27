//! `trit prove --normalize`：把单个表达式化为规范有理式（两个表达式时转规范化判等）。
//! 共享 `--int` 的整数展开语义：分子/分母展开成 `Z[x…]` 多项式，约去最大公因子（含整数内容），分母首项为正。

use std::fmt::Write as _;

use anyhow::{Result, bail};
use serde_json::{Value, json};
use trit_mdd::ratfunc::{RatError, RatFunc, simplify_rat};
use trit_mdd::{IntOverflow, MultiPoly, VAR_COUNT, Var};

use super::int::render::fmt_multipoly;
use super::int::terms_json;
use super::report::{Note, report};
use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit};

/// 规范化失败的结构化原因（文本和 JSON 共用）。
pub(super) enum NormError {
    Budget { terms: usize, limit: usize },
    Math(RatError),
    Parse(anyhow::Error),
}
impl std::fmt::Display for NormError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Budget { terms, limit } => {
                write!(f, "预估展开 {terms} 项，超过 --max-terms {limit}")
            }
            Self::Math(reason) => write!(f, "{reason}"),
            Self::Parse(error) => write!(f, "解析失败：{error}"),
        }
    }
}
pub(super) struct Normalized {
    pub(super) text: String,
    pub(super) num: MultiPoly,
    pub(super) den: MultiPoly,
    pub(super) vars: Vec<&'static str>,
    pub(super) cancelled: bool,
}
pub(crate) fn run(args: &ProveArgs) -> Result<()> {
    let Some(src) = &args.left else {
        bail!("--normalize 需要一个表达式，例如 trit prove --normalize \"(x^2-1)/(x-1)\"");
    };
    if args.right.is_some() {
        return super::normalize_equiv::run(args);
    }
    let mut text = String::new();
    let mut json = base_json("normalize", src, "", None);
    let code = match compute(src, args.limits.max_terms) {
        Ok(normalized) => {
            let num_text = fmt_multipoly(&normalized.num);
            let den_text = fmt_multipoly(&normalized.den);
            let _ = writeln!(text, "规范形：{}", normalized.text);
            let _ = writeln!(text, "  后端：Z[x,…] 展开 + 本原伪余式 GCD");
            let _ = writeln!(text, "  分子：{num_text}");
            let _ = writeln!(text, "  分母：{den_text}");
            if normalized.cancelled {
                let _ = writeln!(text, "  约分：已化简为互素规范形");
            } else {
                let _ = writeln!(text, "  约分：已是互素形式");
            }
            let numerator = terms_json(&normalized.num);
            let denominator = terms_json(&normalized.den);
            json["statement"]["rhs"] = json!(normalized.text);
            json["verdict"] = json!("simplified");
            json["vars"] = json!(normalized.vars);
            json["cancelled"] = json!(normalized.cancelled);
            json["numerator"] = numerator.clone();
            json["denominator"] = denominator.clone();
            json["certificate"] = json!({
                "kind": "rational-normal-form",
                "vars": normalized.vars,
                "numerator": numerator,
                "denominator": denominator,
            });
            0
        }
        Err(error) => {
            let (kind, hint) = match &error {
                NormError::Budget { .. } => ("term-budget", "调大 --max-terms，或缩小表达式规模"),
                NormError::Math(RatError::ZeroDenominator) => {
                    ("zero-denominator", "分母恒为零，这个式子没有定义")
                }
                NormError::Math(RatError::Overflow(_)) => {
                    ("overflow", "缩小规模：整数中间系数越过 i128 上限")
                }
                NormError::Math(RatError::Inexact) => ("inexact", "内部不变量被破坏，未产出结论"),
                NormError::Parse(_) => ("parse", "检查表达式语法"),
            };
            let _ = writeln!(text, "判不了：{src}");
            let _ = writeln!(text, "  后端：Z[x,…] 有理式规范形");
            let _ = writeln!(text, "  原因：{error}");
            let _ = writeln!(text, "  提示：{hint}");
            json["verdict"] = json!("unknown");
            json["reason"] = json!({"kind": kind, "detail": error.to_string()});
            1
        }
    };
    emit(&json, &text, args)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}
pub(crate) fn check_normalize(
    value: &Value,
    lhs_src: &str,
    rhs_src: &str,
    verdict: &str,
) -> Result<Note> {
    if value["certificate"]["kind"] == "rational-equivalence" {
        return super::normalize_equiv::check(value, lhs_src, rhs_src, verdict);
    }
    if verdict != "simplified" {
        bail!("证书结论 {verdict:?} 没有可复核的规范形");
    }
    let normalized = compute(lhs_src, usize::MAX).map_err(|error| anyhow::anyhow!("{error}"))?;
    if normalized.text != rhs_src {
        bail!(
            "证书里的规范形与复算结果不一致：证书 {rhs_src}，复算 {}",
            normalized.text
        );
    }
    let certificate = &value["certificate"];
    if certificate["kind"] != "rational-normal-form" {
        bail!(
            "未知证书种类 {:?}",
            certificate["kind"].as_str().unwrap_or("未写")
        );
    }
    let numerator = terms_json(&normalized.num);
    let denominator = terms_json(&normalized.den);
    if certificate["numerator"] != numerator || certificate["denominator"] != denominator {
        bail!("证书里的分子/分母项表与复算结果不一致");
    }
    if value["numerator"] != numerator || value["denominator"] != denominator {
        bail!("证书顶层的分子/分母项表与复算结果不一致");
    }
    if value["vars"] != json!(normalized.vars) || certificate["vars"] != json!(normalized.vars) {
        bail!("证书里的变量表与复算结果不一致");
    }
    if value["cancelled"] != json!(normalized.cancelled) {
        bail!("证书里的 cancelled 与复算结果不一致");
    }
    report(Ok("simplified"), "normalize", None)
}
pub(super) fn compute(src: &str, max_terms: usize) -> Result<Normalized, NormError> {
    let expr = parse_source(src).map_err(NormError::Parse)?;
    let (num_expr, den_expr) = super::expr_ops::to_fraction(&expr);
    let terms = num_expr.terms_upper().max(den_expr.terms_upper());
    if terms > max_terms {
        return Err(NormError::Budget {
            terms,
            limit: max_terms,
        });
    }
    let (num, den) = eval(&expr).map_err(NormError::Math)?;
    let result = simplify_rat(&num, &den).map_err(NormError::Math)?;
    let cancelled = result.num != num || result.den != den;
    let text = render_rational(&result);
    Ok(Normalized {
        text,
        num: result.num,
        den: result.den,
        vars: collect_vars(&expr),
        cancelled,
    })
}
fn collect_vars(expr: &PExpr) -> Vec<&'static str> {
    let mut found = [false; VAR_COUNT];
    expr.collect_vars(&mut found);
    (0..VAR_COUNT)
        .filter(|&index| found[index])
        .map(|index| Var(index as u8).name())
        .collect()
}
fn render_rational(value: &RatFunc) -> String {
    let numerator = fmt_multipoly(&value.num);
    if value.den == MultiPoly::one() {
        return numerator;
    }
    let denominator = fmt_multipoly(&value.den);
    if value.num.total_degree() == Some(0) && value.den.total_degree() == Some(0) {
        format!("{numerator}/{denominator}")
    } else {
        format!("({numerator})/({denominator})")
    }
}
fn math(error: IntOverflow) -> RatError {
    RatError::Overflow(error)
}

fn eval(expr: &PExpr) -> Result<(MultiPoly, MultiPoly), RatError> {
    match expr {
        PExpr::Const(value) => Ok((MultiPoly::constant(i128::from(*value)), MultiPoly::one())),
        PExpr::Var(var) => Ok((MultiPoly::var(*var), MultiPoly::one())),
        PExpr::Neg(inner) => {
            let (num, den) = eval(inner)?;
            Ok((num.neg().map_err(math)?, den))
        }
        PExpr::Add(lhs, rhs) | PExpr::Sub(lhs, rhs) => {
            let (ln, ld) = eval(lhs)?;
            let (rn, rd) = eval(rhs)?;
            let left = ln.mul(&rd).map_err(math)?;
            let right = rn.mul(&ld).map_err(math)?;
            let num = if matches!(expr, PExpr::Add(..)) {
                left.add(&right).map_err(math)?
            } else {
                left.sub(&right).map_err(math)?
            };
            let den = ld.mul(&rd).map_err(math)?;
            Ok((num, den))
        }
        PExpr::Mul(lhs, rhs) => {
            let (ln, ld) = eval(lhs)?;
            let (rn, rd) = eval(rhs)?;
            Ok((ln.mul(&rn).map_err(math)?, ld.mul(&rd).map_err(math)?))
        }
        PExpr::Div(lhs, rhs) => {
            let (ln, ld) = eval(lhs)?;
            let (rn, rd) = eval(rhs)?;
            if rn.is_zero() {
                return Err(RatError::ZeroDenominator);
            }
            Ok((ln.mul(&rd).map_err(math)?, ld.mul(&rn).map_err(math)?))
        }
        PExpr::Pow(base, exp) => {
            let (num, den) = eval(base)?;
            let exp = *exp as usize;
            Ok((num.pow(exp).map_err(math)?, den.pow(exp).map_err(math)?))
        }
    }
}
