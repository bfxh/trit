//! 整数后端的判定：解析、交叉相乘、展开、逐项比较。

use anyhow::{Context, Result, bail};
use trit_mdd::{Var, variables};

use super::super::PExpr;
use super::super::expr_ops::to_fraction;
use super::super::source::parse_source;
use super::rat::{is_one, mul, to_rat};
use super::{ZJudged, ZVerdict};

pub(crate) fn judge(left: &str, right: &str, max_terms: usize) -> Result<ZJudged> {
    let lhs_expr = parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?;
    let rhs_expr = parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?;
    // 项数估计放在交叉相乘之后：`a/b ≡ c/d` 展开的是 `a*d` 与 `c*b`，不是原来的分子。
    let (lhs_num, lhs_den) = to_fraction(&lhs_expr);
    let (rhs_num, rhs_den) = to_fraction(&rhs_expr);
    let terms = PExpr::Mul(Box::new(lhs_num), Box::new(rhs_den))
        .terms_upper()
        .max(PExpr::Mul(Box::new(rhs_num), Box::new(lhs_den)).terms_upper());
    let lhs = to_rat(&lhs_expr);
    let rhs = to_rat(&rhs_expr);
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
    let verdict = if terms > max_terms {
        ZVerdict::OverBudget {
            terms,
            limit: max_terms,
        }
    } else {
        match (cross_l.eval(), cross_r.eval()) {
            (Ok(left), Ok(right)) => match left.first_difference(&right) {
                None => ZVerdict::Proven { expanded: left },
                Some((term, lhs, rhs)) => ZVerdict::Refuted {
                    term,
                    lhs,
                    rhs,
                    left,
                    right,
                },
            },
            (Err(reason), _) | (_, Err(reason)) => ZVerdict::Unknown(reason),
        }
    };
    Ok(ZJudged {
        rational,
        need,
        vars,
        ring,
        verdict,
    })
}
