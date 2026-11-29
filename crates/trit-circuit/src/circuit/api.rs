//! 电路模块的公共 API 再导出；`circuit/mod.rs` 只保留模块接线。

pub use super::analyze::{analyze, analyze_faults};
pub use super::sim::{DEFAULT_EXACT_BUDGET, propagate, propagate_exact, propagate_exact_with_jobs};
pub use super::types::*;
#[cfg(feature = "sat")]
pub use super::xpessimism::{XOutcome, XPessimismReport, analyze_x_pessimism};

pub(crate) use super::graph::{fanout_counts, topological_order};
pub(crate) use super::validate::validate;
