//! `--mod-n` 的判定：有理式归约、分母检查、模展开与逐项比较。

use super::super::PExpr;
use super::super::expr_ops::{is_one, to_fraction};
use super::super::source::parse_source;
use super::ast::{is_zero, to_expr};
use super::{ModJudged, ModVerdict, width};
use anyhow::{Context, Result, bail};
use trit_mdd::{Var, expand, variables};

/// 判定一次，不打印、不退出。`max_terms` 只约束这次要展开的规模：`None` 不限
/// （流水线预筛用——它是降级结论的唯一来源，拒了没有退路），`Some(n)` 是显式预算。
pub(crate) fn judge(
    left: &str,
    right: &str,
    modulus: u64,
    max_terms: Option<usize>,
) -> Result<ModJudged> {
    if modulus < 2 {
        bail!("模数必须 ≥ 2，收到 {modulus}");
    }
    let lhs = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    let (lhs_num, lhs_den) = to_fraction(&lhs);
    let (rhs_num, rhs_den) = to_fraction(&rhs);
    // 分母恒为零的式子没有定义。必须在交叉相乘之前查：否则两侧都乘成零，什么都「证成」。
    for (side, den) in [("左侧", &lhs_den), ("右侧", &rhs_den)] {
        if is_zero(den, modulus)? {
            bail!("{side}的分母在模 {modulus} 下恒为零，这个式子没有定义");
        }
    }
    let rational = !is_one(&lhs_den) || !is_one(&rhs_den);
    let cross_l = PExpr::Mul(Box::new(lhs_num), Box::new(rhs_den));
    let cross_r = PExpr::Mul(Box::new(rhs_num), Box::new(lhs_den));
    // 估计的是交叉相乘后要展开的两个式子，不是原来的分子。
    let terms = cross_l.terms_upper().max(cross_r.terms_upper());
    if let Some(limit) = max_terms.filter(|&limit| terms > limit) {
        return Ok(ModJudged {
            modulus,
            need: 0,
            vars: Vec::new(),
            ring: format!("Z/{modulus}Z"),
            rational,
            wide: None,
            lhs: None,
            rhs: None,
            verdict: ModVerdict::OverBudget { terms, limit },
        });
    }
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
        wide: width::integer_bound(&cross_l, &cross_r, modulus),
        lhs: lhs_poly,
        rhs: rhs_poly,
        verdict,
    })
}
