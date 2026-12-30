//! 判定的两种产物：说给人听的结论，和 `auto` 要复用的整份中间结果。
//!
//! 字段故意开在 `prove` 里而不是模块内：`auto` 要读 `wide` 和 `verdict` 自己决定措辞，
//! 但再往外就不该看见这些。

use trit_mdd::{ModError, ModPoly, Term};

/// 判定结果。与渲染分开，是因为 `auto` 要复用判定、自己决定怎么说。
pub(in crate::prove) enum ModVerdict {
    Proven,
    Refuted { term: Term, lhs: u64, rhs: u64 },
    Unknown(ModError),
    OverBudget { terms: usize, limit: usize },
}

/// 一次模 `n` 判定的全部中间结果。
pub(in crate::prove) struct ModJudged {
    pub(in crate::prove) modulus: u64,
    pub(in crate::prove) need: usize,
    pub(in crate::prove) vars: Vec<&'static str>,
    pub(in crate::prove) ring: String,
    pub(in crate::prove) rational: bool,
    /// 交叉相乘两侧的系数 1-范数之和；小于模数时「模下相等」即整数恒等。
    pub(in crate::prove) wide: Option<u128>,
    pub(in crate::prove) lhs: Option<ModPoly>,
    pub(in crate::prove) rhs: Option<ModPoly>,
    pub(in crate::prove) verdict: ModVerdict,
}
