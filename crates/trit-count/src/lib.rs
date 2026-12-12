//! Exact model counting for ternary expressions.
//!
//! Pipeline: expression → dual-rail CNF (`cnf`) → DPLL + component caching
//! (`dpll`), cross-checked against an exhaustive oracle (`oracle`) at small
//! variable counts and against the dual-rail BDD counter (`trit-bdd`) at any
//! size the BDD budget allows.
//!
//! Counts are `u128`; a subproblem with 128 or more free Boolean variables
//! panics instead of wrapping.
//!
//! With the optional `gpu` feature, pure ternary exhaustive checks at 10–12
//! variables are evaluated by the `gpu` backend and fall back to the CPU oracle
//! when no GPU adapter is available, binary variables are present, or
//! constraints are non-empty.

#![forbid(unsafe_code)]

pub mod cnf;
mod crosscheck;
pub mod dpll;
#[cfg(feature = "gpu")]
pub mod gpu;
pub mod oracle;
pub mod policy;

pub use crosscheck::crosscheck_under_with_limits;

use std::collections::HashSet;
use std::time::Duration;

use trit_bdd::BddRequest;

pub use trit_bdd::{BddError, BddLimits};
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;

pub use dpll::{CountResult, CountStats};

/// BDD 引擎的节点预算。
///
/// 随机深表达式会让 dual-rail BDD 膨胀，对拍时给一个远小于
/// `BddLimits::default()` 的上限，超了就报 `BudgetExceeded` 而不是拖死整轮。
pub const CROSSCHECK_BDD_LIMITS: BddLimits = BddLimits { max_nodes: 200_000 };

/// Counts satisfying assignments through the CNF + DPLL path.
#[must_use]
pub fn count_models(
    expr: &Expr,
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) -> CountResult {
    count_models_under(expr, &[], vars, binary, alg, target)
}

/// Counts assignments where every constraint is `True` and `expr == target`.
#[must_use]
pub fn count_models_under(
    expr: &Expr,
    constraints: &[Expr],
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) -> CountResult {
    let cnf =
        cnf::Encoder::new(alg, vars, binary).encode_with_constraints(expr, constraints, target);
    dpll::count_cnf(&cnf)
}

/// Counts assignments through the dual-rail BDD engine (third independent path).
///
/// 返回 `Err` 表示 BDD 侧被节点预算或 `u128` 容量拦下，而不是计数不一致。
pub fn count_models_bdd(
    expr: &Expr,
    constraints: &[Expr],
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
    limits: BddLimits,
) -> Result<u128, BddError> {
    let request = BddRequest {
        order: None,
        limits,
    };
    trit_bdd::count_models_bdd(expr, constraints, vars, binary, alg, target, &request)
}

/// Agreement between the DPLL counter, the exhaustive oracle and the BDD counter.
#[derive(Clone, Debug)]
pub struct CrosscheckReport {
    /// Count from the CNF + DPLL engine.
    pub dpll_count: u128,
    /// Count from exhaustive enumeration.
    pub exhaustive_count: u128,
    /// Count from the BDD engine; `None` when it was refused by a budget.
    pub bdd_count: Option<u128>,
    /// Why the BDD engine refused, when it did.
    pub bdd_error: Option<String>,
    /// Whether every engine that produced a count agrees.
    pub matches: bool,
    /// Whether all three engines produced a count and agree.
    pub three_way: bool,
    /// DPLL counters.
    pub stats: CountStats,
    /// DPLL wall time.
    pub dpll_time: Duration,
    /// Exhaustive wall time.
    pub exhaustive_time: Duration,
    /// BDD wall time.
    pub bdd_time: Duration,
}

/// Runs the DPLL, exhaustive and BDD counters and compares them.
#[must_use]
pub fn crosscheck(
    expr: &Expr,
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) -> CrosscheckReport {
    crosscheck_under(expr, &[], vars, binary, alg, target)
}

/// Runs the three counters with constraints and compares them.
#[must_use]
pub fn crosscheck_under(
    expr: &Expr,
    constraints: &[Expr],
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) -> CrosscheckReport {
    crosscheck_under_with_limits(
        expr,
        constraints,
        vars,
        binary,
        alg,
        target,
        CROSSCHECK_BDD_LIMITS,
    )
}
