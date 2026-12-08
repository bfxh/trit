//! `prove --mod-n`：`Z/nZ[x,y,z]` 后端。
//!
//! 定位夹在 `--int` 与 `GF(3)` 之间：`--int` 结论最硬但必须展开、系数越过 `i128` 就
//! 报 `Unknown`；`GF(2)`/`GF(3)` 不展开、靠特征小。`Z/nZ` 每步取模，能判 `(x+1)^1000`。
//!
//! 强弱方向决定结论怎么用：`Z` 上成立蕴含在 `Z/nZ` 上成立，所以这里的**证伪可以原样
//! 采信**；反过来不成立，所以「证成」只说明模 `n` 相等，输出里必须写明这一点。
//!
//! 除法按交叉相乘归约：`a/b ≡ c/d` 判 `a*d ≡ c*b`。这是**充分**条件——证的是有理
//! 函数恒等，不保证分母不为零处有定义；合数模下有零因子，交叉相乘也不是必要条件。
//!
//! 证书 `kind` 是 `modn-expansion` 而非 `expansion`，否则 `--check` 分不清一张系数
//! 表是模 `n` 的还是整数展开的。

mod ast;
mod cert;
mod fail;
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
    OverBudget { terms: usize, limit: usize },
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
    let (d, n) = (poly.total_degree().unwrap_or(0), poly.term_count());
    if n > 8 {
        return format!("共 {n} 项，总次数 {d}");
    }
    format!("{poly}（{n} 项，总次数 {d}）")
}

pub(super) fn terms_json(poly: &ModPoly) -> Value {
    let mut rows = Vec::new();
    for (t, c) in poly.terms() {
        rows.push(json!([t, c]));
    }
    Value::Array(rows)
}
