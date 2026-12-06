//! `prove --mod-n`：`Z/nZ[x,y,z]` 后端。
//!
//! 定位是夹在 `--int` 与 `GF(3)` 之间：`--int` 结论最硬，但必须展开、系数一经越过
//! `i128` 就报 `Unknown`；`GF(2)` / `GF(3)` 不展开，靠的是特征太小。`Z/nZ` 每步取模，
//! 所以能判 `(x+1)^1000` 这类 `--int` 判不了的式子。
//!
//! 强弱方向决定结论怎么用：`Z` 上成立蕴含在 `Z/nZ` 上成立，所以这里的**证伪可以原样
//! 采信**；反过来不成立，所以「证成」只说明模 `n` 相等，输出里必须写明这一点。
//!
//! 证书的 `kind` 是 `modn-expansion` 而不是 `expansion`：后者是整数展开表的标签，
//! 共用会让 `--check` 分不清一张系数表是模 `n` 的还是一次整数展开的。

mod cert;
mod run;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};
use trit_mdd::{IntExpr, ModError, ModPoly, Term, Var, expand, variables};

use super::PExpr;
use super::source::parse_source;

pub(super) use cert::check_modn;
pub(super) use run::run_mod;

/// 判定结果。与渲染分开，是因为 `auto` 要复用判定、自己决定怎么说。
pub(super) enum ModVerdict {
    Proven,
    Refuted { term: Term, lhs: u64, rhs: u64 },
    Unknown(ModError),
}

/// 一次模 `n` 判定的全部中间结果。
pub(super) struct ModJudged {
    pub(super) modulus: u64,
    pub(super) need: usize,
    pub(super) vars: Vec<&'static str>,
    pub(super) ring: String,
    pub(super) lhs: Option<ModPoly>,
    pub(super) rhs: Option<ModPoly>,
    pub(super) verdict: ModVerdict,
}

/// `PExpr` → `IntExpr`。除法在这里没有位置：`Z/nZ` 上判有理式要先保证分母可逆，
/// 那是另一套语义，不在这个后端里混。
pub(super) fn to_expr(expr: &PExpr) -> Result<IntExpr> {
    match expr {
        PExpr::Const(value) => Ok(IntExpr::constant(i128::from(*value))),
        PExpr::Var(var) => Ok(IntExpr::Var(*var)),
        PExpr::Add(a, b) => Ok(IntExpr::plus(to_expr(a)?, to_expr(b)?)),
        PExpr::Sub(a, b) => Ok(IntExpr::minus(to_expr(a)?, to_expr(b)?)),
        PExpr::Mul(a, b) => Ok(IntExpr::times(to_expr(a)?, to_expr(b)?)),
        PExpr::Pow(base, exp) => Ok(IntExpr::pow(to_expr(base)?, *exp as usize)),
        PExpr::Neg(inner) => Ok(IntExpr::Neg(Box::new(to_expr(inner)?))),
        PExpr::Div(..) => bail!("--mod-n 不支持除法；要判有理式请用 --int"),
    }
}

/// 判定一次，不打印、不退出。`auto` 与 `run_mod` 共用。
pub(super) fn judge(left: &str, right: &str, modulus: u64) -> Result<ModJudged> {
    let lhs = to_expr(&parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?)?;
    let rhs = to_expr(&parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?)?;
    let need = lhs.degree_bound().max(rhs.degree_bound());
    let vars: Vec<&'static str> = {
        let mut all = variables(&lhs);
        for var in variables(&rhs) {
            if !all.contains(&var) {
                all.push(var);
            }
        }
        all.sort();
        all.into_iter().map(Var::name).collect()
    };
    let ring = format!("Z/{modulus}Z[{}]", vars.join(","));
    let (verdict, lhs_poly, rhs_poly) = match (expand(&lhs, modulus), expand(&rhs, modulus)) {
        (Ok(l), Ok(r)) => match l.first_difference(&r) {
            None => (ModVerdict::Proven, Some(l), Some(r)),
            Some((term, lhs, rhs)) => (ModVerdict::Refuted { term, lhs, rhs }, Some(l), Some(r)),
        },
        (Err(error), _) | (_, Err(error)) => (ModVerdict::Unknown(error), None, None),
    };
    Ok(ModJudged {
        modulus,
        need,
        vars,
        ring,
        lhs: lhs_poly,
        rhs: rhs_poly,
        verdict,
    })
}

pub(super) fn describe(poly: &ModPoly) -> String {
    let degree = poly.total_degree().unwrap_or(0);
    if poly.term_count() <= 8 {
        format!("{poly}（{} 项，总次数 {degree}）", poly.term_count())
    } else {
        format!("共 {} 项，总次数 {degree}", poly.term_count())
    }
}

pub(super) fn terms_json(poly: &ModPoly) -> Value {
    Value::Array(
        poly.terms()
            .map(|(term, coeff)| json!([term, coeff]))
            .collect(),
    )
}
