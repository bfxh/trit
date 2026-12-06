//! `prove --mod-n`：`Z/nZ[x,y,z]` 后端。
//!
//! 定位是夹在 `--int` 与 `GF(3)` 之间：`--int` 结论最硬，但必须展开、系数一经越过
//! `i128` 就报 `Unknown`；`GF(2)` / `GF(3)` 不展开，靠的是特征太小。`Z/nZ` 每步取模，
//! 所以能判 `(x+1)^1000` 这类 `--int` 判不了的式子。
//!
//! 强弱方向决定结论怎么用：`Z` 上成立蕴含在 `Z/nZ` 上成立，所以这里的**证伪可以原样
//! 采信**；反过来不成立，所以「证成」只说明模 `n` 相等，输出里必须写明这一点。
//! 这一版不出证书——把「模 n 相等」写成 `kind: expansion` 的证书，容易被读成整数恒等。

use std::fmt::Write as _;

use anyhow::{Context, Result, bail};
use serde_json::json;
use trit_mdd::{IntExpr, ModError, ModPoly, Var, expand, fmt_term, variables};

use super::source::parse_source;
use super::{PExpr, ProveArgs, base_json, emit};

/// `PExpr` → `IntExpr`。除法在这里没有位置：`Z/nZ` 上判有理式要先保证分母可逆，
/// 那是另一套语义，不在这个后端里混。
fn to_expr(expr: &PExpr) -> Result<IntExpr> {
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

fn describe(poly: &ModPoly) -> String {
    let degree = poly.total_degree().unwrap_or(0);
    if poly.term_count() <= 8 {
        format!("{poly}（{} 项，总次数 {degree}）", poly.term_count())
    } else {
        format!("共 {} 项，总次数 {degree}", poly.term_count())
    }
}

pub(super) fn run_mod(left: &str, right: &str, modulus: u64, opts: &ProveArgs) -> Result<()> {
    if opts.cert.is_some() {
        bail!(
            "--mod-n 不出证书：结论只在模 {modulus} 下成立，写成证书容易被读成整数恒等；要证书请用 --int"
        );
    }
    let lhs = to_expr(&parse_source(left).with_context(|| format!("左侧表达式 {left:?}"))?)?;
    let rhs = to_expr(&parse_source(right).with_context(|| format!("右侧表达式 {right:?}"))?)?;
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
    let ring = format!("Z/{modulus}Z[{}]", vars.join(","));
    let field = json!({"ring": format!("Z/{modulus}Z"), "modulus": modulus, "vars": vars});

    let mut text = String::new();
    let (poly_l, poly_r) = match (expand(&lhs, modulus), expand(&rhs, modulus)) {
        (Ok(lhs_poly), Ok(rhs_poly)) => (lhs_poly, rhs_poly),
        (Err(reason), _) | (_, Err(reason)) => {
            let mut json = base_json("modn", left, right, None);
            json["field"] = field;
            json["degree_bound"] = json!(need);
            json["verdict"] = json!("unknown");
            json["reason"] = json!({"kind": "mod-expansion", "detail": reason.to_string()});
            let _ = writeln!(text, "判不了：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{ring} 模展开");
            let _ = writeln!(text, "  原因：{reason}");
            let hint = match &reason {
                ModError::BadModulus(_) => "模数必须 ≥ 2",
                _ => "降低指数或项数；换更大的模数不解决溢出",
            };
            let _ = writeln!(text, "  提示：{hint}");
            emit(&json, &text, opts)?;
            std::process::exit(1);
        }
    };

    let mut json = base_json("modn", left, right, None);
    json["field"] = field;
    json["degree_bound"] = json!(need);
    let code = match poly_l.first_difference(&poly_r) {
        None => {
            let _ = writeln!(text, "证成：{left} ≡ {right}");
            let _ = writeln!(text, "  后端：{ring} 模展开");
            let _ = writeln!(text, "  展开：{}", describe(&poly_l));
            let _ = writeln!(
                text,
                "  注意：模 {modulus} 下相等，不是整数恒等——反例方向才可采信"
            );
            json["verdict"] = json!("proven");
            0
        }
        Some((term, left_coeff, right_coeff)) => {
            let _ = writeln!(text, "证伪：{left} ≢ {right}");
            let _ = writeln!(text, "  后端：{ring} 模展开");
            let _ = writeln!(
                text,
                "  反例：{} 项的系数 左 = {left_coeff}，右 = {right_coeff}",
                fmt_term(&term)
            );
            let _ = writeln!(
                text,
                "  注意：模 {modulus} 下不等，整数上一定不等——这个方向可以直接采信"
            );
            json["verdict"] = json!("refuted");
            json["counterexample"] = json!({
                "kind": "coefficient-mismatch",
                "modulus": modulus,
                "term": term,
                "lhs": left_coeff,
                "rhs": right_coeff,
            });
            2
        }
    };

    emit(&json, &text, opts)?;
    if code == 0 {
        Ok(())
    } else {
        std::process::exit(code)
    }
}
