//! `prove` 的 `Z[x,y,z]` 后端：整数展开、逐项比较、证书复核。
//!
//! 与另两个后端的差别不只是算法，还有**语义强度**：`Z` 上成立蕴含每个有限域上都成立。
//! 除法也只在这里有意义：`a/b ≡ c/d` 归约成 `a*d ≡ c*b`，证的是**有理函数**恒等，
//! 不保证两侧在分母为零的点上有定义。

use anyhow::{Context, Result, bail};
use trit_mdd::{IntOverflow, IntVerdict, MultiPoly, Term, Var, prove_int_identity, variables};

use super::PExpr;
use super::expr_ops::to_fraction;
use super::source::parse_source;

pub(crate) use cert::{parse_i128_field, term_from_json, terms_from_json, terms_json};
use rat::is_one;
pub(crate) use rat::{mul, to_rat};
pub(super) use run::{describe_int, run_int};

mod cert;
mod rat;
mod render;
mod run;

/// 整数后端的判定。比 `IntVerdict` 多一个「预算拒」：项数估计超限时根本不该展开，
/// 但这不是溢出，也不能塞进 `IntOverflow`（那个类型只有一个 `term` 字段）。
pub(super) enum ZVerdict {
    Proven { expanded: MultiPoly },
    Refuted { term: Term, lhs: i128, rhs: i128 },
    Unknown(IntOverflow),
    OverBudget { terms: usize, limit: usize },
}

/// 一次整数判定的全部中间结果。`auto` 复用它，不重复解析与交叉相乘。
pub(super) struct ZJudged {
    pub(super) rational: bool,
    pub(super) need: usize,
    pub(super) vars: Vec<&'static str>,
    pub(super) ring: String,
    pub(super) verdict: ZVerdict,
}

pub(super) fn judge(left: &str, right: &str, max_terms: usize) -> Result<ZJudged> {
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
        match prove_int_identity(&cross_l, &cross_r) {
            IntVerdict::Proven { expanded } => ZVerdict::Proven { expanded },
            IntVerdict::Refuted { term, lhs, rhs } => ZVerdict::Refuted { term, lhs, rhs },
            IntVerdict::Unknown { reason } => ZVerdict::Unknown(reason),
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
