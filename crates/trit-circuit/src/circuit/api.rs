//! 电路模块的公共 API 再导出；`circuit/mod.rs` 只保留模块接线。
pub use super::analyze::{analyze, analyze_faults};
#[rustfmt::skip]
pub use super::sim::{DEFAULT_EXACT_BUDGET, NamedTable, propagate, propagate_exact, propagate_exact_with_jobs, simulate_output, simulate_outputs};
pub(crate) use super::graph::{fanout_counts, topological_order};
pub use super::types::*;
pub(crate) use super::validate::validate;
#[cfg(feature = "sat")]
pub use super::xpessimism::{XOutcome, XPessimismReport, analyze_x_pessimism};
