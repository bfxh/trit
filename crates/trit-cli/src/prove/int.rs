//! `prove` 的 `Z[x,y,z]` 后端：整数展开、逐项比较、证书复核。
//!
//! 与另两个后端的差别不只是算法，还有**语义强度**：`Z` 上成立蕴含每个有限域上都成立。
//! 除法也只在这里有意义：`a/b ≡ c/d` 归约成 `a*d ≡ c*b`，证的是**有理函数**恒等，
//! 不保证两侧在分母为零的点上有定义。

use trit_mdd::{IntOverflow, MultiPoly, Term};

pub(crate) use cert::{parse_i128_field, term_from_json, terms_from_json, terms_json};
pub(super) use judge::judge;
pub(crate) use rat::{mul, to_rat};
pub(super) use run::{describe_int, run_int};

mod cert;
mod judge;
mod rat;
pub(crate) mod render;
mod run;

/// 整数后端的判定。比 `IntVerdict` 多一个「预算拒」：项数估计超限时根本不该展开，
/// 但这不是溢出，也不能塞进 `IntOverflow`（那个类型只有一个 `term` 字段）。
pub(super) enum ZVerdict {
    Proven {
        expanded: MultiPoly,
    },
    Refuted {
        term: Term,
        lhs: i128,
        rhs: i128,
        /// 两张完整展开表：证伪证书也要带上，`--check` 才有东西可复算。
        left: MultiPoly,
        right: MultiPoly,
    },
    Unknown(IntOverflow),
    OverBudget {
        terms: usize,
        limit: usize,
    },
}

/// 一次整数判定的全部中间结果。`auto` 复用它，不重复解析与交叉相乘。
pub(super) struct ZJudged {
    pub(super) rational: bool,
    pub(super) need: usize,
    pub(super) vars: Vec<&'static str>,
    pub(super) ring: String,
    pub(super) verdict: ZVerdict,
}
