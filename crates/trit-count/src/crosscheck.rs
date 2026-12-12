//! Crosscheck orchestration: DPLL + exhaustive oracle + BDD.

use std::collections::HashSet;
use std::time::Instant;

use trit_bdd::BddLimits;
use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;

#[cfg(feature = "gpu")]
use crate::gpu;
use crate::{CrosscheckReport, count_models_bdd, count_models_under, oracle};

/// 同 [`crate::crosscheck_under`]，但 BDD 侧的节点预算由调用方给。
///
/// 预算拦下时只有两路出数：`matches` 仍可成立，`three_way` 必须为假。
#[must_use]
pub fn crosscheck_under_with_limits(
    expr: &Expr,
    constraints: &[Expr],
    vars: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
    bdd_limits: BddLimits,
) -> CrosscheckReport {
    let start = Instant::now();
    let result = count_models_under(expr, constraints, vars, binary, alg, target);
    let dpll_time = start.elapsed();

    let start = Instant::now();
    #[cfg(feature = "gpu")]
    let exhaustive_count = {
        let use_gpu = constraints.is_empty()
            && binary.is_empty()
            && (gpu::MIN_VARS..=gpu::MAX_VARS).contains(&vars.len());
        if use_gpu {
            gpu::count_exhaustive(expr, vars, alg, target).unwrap_or_else(|| {
                oracle::count_exhaustive_under(expr, constraints, vars, binary, alg, target)
            })
        } else {
            oracle::count_exhaustive_under(expr, constraints, vars, binary, alg, target)
        }
    };
    #[cfg(not(feature = "gpu"))]
    let exhaustive_count =
        oracle::count_exhaustive_under(expr, constraints, vars, binary, alg, target);
    let exhaustive_time = start.elapsed();

    let start = Instant::now();
    let bdd = count_models_bdd(expr, constraints, vars, binary, alg, target, bdd_limits);
    let bdd_time = start.elapsed();
    let (bdd_count, bdd_error) = match bdd {
        Ok(count) => (Some(count), None),
        Err(error) => (None, Some(error.to_string())),
    };

    let dpll_exact = result.stats.overflows == 0;
    let agrees = |count: u128| count == result.count;
    let matches = dpll_exact && agrees(exhaustive_count) && bdd_count.is_none_or(agrees);
    let three_way = dpll_exact && bdd_count.is_some_and(agrees);
    CrosscheckReport {
        dpll_count: result.count,
        exhaustive_count,
        bdd_count,
        bdd_error,
        matches,
        three_way,
        stats: result.stats,
        dpll_time,
        exhaustive_time,
        bdd_time,
    }
}
