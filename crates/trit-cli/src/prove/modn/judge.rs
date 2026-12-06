//! `--mod-n` 的判定：有理式归约、分母检查、模展开与逐项比较。

use anyhow::{Context, Result, bail};
use trit_mdd::{IntExpr, Var, expand, variables};

use super::super::PExpr;
use super::super::expr_ops::{is_one, to_fraction};
use super::super::source::parse_source;
use super::{ModJudged, ModVerdict};

/// `PExpr` → `IntExpr`。除法不在这里出现：调用方已经交叉相乘过。
pub(super) fn to_expr(expr: &PExpr) -> Result<IntExpr> {
    match expr {
        PExpr::Const(value) => Ok(IntExpr::constant(i128::from(*value))),
        PExpr::Var(var) => Ok(IntExpr::Var(*var)),
        PExpr::Add(a, b) => Ok(IntExpr::plus(to_expr(a)?, to_expr(b)?)),
        PExpr::Sub(a, b) => Ok(IntExpr::minus(to_expr(a)?, to_expr(b)?)),
        PExpr::Mul(a, b) => Ok(IntExpr::times(to_expr(a)?, to_expr(b)?)),
        PExpr::Pow(base, exp) => Ok(IntExpr::pow(to_expr(base)?, *exp as usize)),
        PExpr::Neg(inner) => Ok(IntExpr::Neg(Box::new(to_expr(inner)?))),
        PExpr::Div(..) => bail!("内部错误：交叉相乘后仍有除法"),
    }
}

fn is_zero(expr: &PExpr, modulus: u64) -> Result<bool> {
    match expand(&to_expr(expr)?, modulus) {
        Ok(poly) => Ok(poly.term_count() == 0),
        Err(error) => bail!("检查分母时模展开失败：{error}"),
    }
}

/// 判定一次，不打印、不退出。`auto` 与 `run_mod` 共用。
pub(crate) fn judge(left: &str, right: &str, modulus: u64) -> Result<ModJudged> {
    if modulus < 2 {
        bail!("模数必须 ≥ 2，收到 {modulus}");
    }
    let lhs = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    let (lhs_num, lhs_den) = to_fraction(&lhs);
    let (rhs_num, rhs_den) = to_fraction(&rhs);
    // 分母恒为零的式子没有定义。必须在交叉相乘之前查：否则两侧都乘成零，
    // 任何东西都会被「证成」。
    for (side, den) in [("左侧", &lhs_den), ("右侧", &rhs_den)] {
        if is_zero(den, modulus)? {
            bail!("{side}的分母在模 {modulus} 下恒为零，这个式子没有定义");
        }
    }
    let rational = !is_one(&lhs_den) || !is_one(&rhs_den);
    let cross_l = PExpr::Mul(Box::new(lhs_num), Box::new(rhs_den));
    let cross_r = PExpr::Mul(Box::new(rhs_num), Box::new(lhs_den));
    let lhs_expr = to_expr(&cross_l)?;
    let rhs_expr = to_expr(&cross_r)?;
    let need = lhs_expr.degree_bound().max(rhs_expr.degree_bound());
    let vars: Vec<&'static str> = {
        let mut all = variables(&lhs_expr);
        for var in variables(&rhs_expr) {
            if !all.contains(&var) {
                all.push(var);
            }
        }
        all.sort();
        all.into_iter().map(Var::name).collect()
    };
    let ring = format!("Z/{modulus}Z[{}]", vars.join(","));
    let (verdict, lhs_poly, rhs_poly) =
        match (expand(&lhs_expr, modulus), expand(&rhs_expr, modulus)) {
            (Ok(l), Ok(r)) => match l.first_difference(&r) {
                None => (ModVerdict::Proven, Some(l), Some(r)),
                Some((term, lhs, rhs)) => {
                    (ModVerdict::Refuted { term, lhs, rhs }, Some(l), Some(r))
                }
            },
            (Err(error), _) | (_, Err(error)) => (ModVerdict::Unknown(error), None, None),
        };
    Ok(ModJudged {
        modulus,
        need,
        vars,
        ring,
        rational,
        lhs: lhs_poly,
        rhs: rhs_poly,
        verdict,
    })
}
