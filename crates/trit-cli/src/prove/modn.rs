//! `prove --mod-n`：`Z/nZ[x,y,z]` 后端。
//!
//! 定位是夹在 `--int` 与 `GF(3)` 之间：`--int` 结论最硬，但必须展开、系数一经越过
//! `i128` 就报 `Unknown`；`GF(2)` / `GF(3)` 不展开，靠的是特征太小。`Z/nZ` 每步取模，
//! 所以能判 `(x+1)^1000` 这类 `--int` 判不了的式子。
//!
//! 强弱方向决定结论怎么用：`Z` 上成立蕴含在 `Z/nZ` 上成立，所以这里的**证伪可以原样
//! 采信**；反过来不成立，所以「证成」只说明模 `n` 相等，输出里必须写明这一点。
//!
//! 除法按交叉相乘归约：`a/b ≡ c/d` 判 `a*d ≡ c*b`。这是**充分**条件——它证的是
//! 有理函数恒等，不保证两侧在分母为零的点上有定义；`Z/nZ` 在合数模下有零因子，
//! 交叉相乘也不构成必要条件。
//!
//! 证书的 `kind` 是 `modn-expansion` 而不是 `expansion`：后者是整数展开表的标签，
//! 共用会让 `--check` 分不清一张系数表是模 `n` 的还是一次整数展开的。

mod cert;
mod judge;
mod proven;
mod run;
mod table;

use serde_json::{Value, json};
use trit_mdd::{ModError, ModPoly, Term};

pub(crate) use cert::check_modn;
pub(crate) use judge::judge;
pub(crate) use run::run_mod;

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
    pub(super) rational: bool,
    pub(super) lhs: Option<ModPoly>,
    pub(super) rhs: Option<ModPoly>,
    pub(super) verdict: ModVerdict,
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
