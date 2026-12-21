//! 证明携带的权重编辑计划。
//!
//! 这一层把三件事串起来：
//! 1. [`gauge`]：先把隐藏单元的有符号置换（含残差层耦合）对齐，避免把重参数化误记成编辑；
//! 2. [`row`]：把一行三值权重的“修好哪些样本、保住哪些样本”化成整数 margin 不等式，
//!    用分支定界求最小改动；
//! 3. 计划：从输出层开始求解，解不动时向隐藏层回推，最终编译成事务性的 [`Patch`](crate::edit::Patch)；
//!    每个步骤带逐样本的 [`RowCheck`] 记录，[`verify_plan`] 只靠整数算术复核。

mod candidates;
pub mod gauge;
mod guard;
mod lean_probe;
mod lift;
pub mod row;
mod types;
mod verify;
pub use gauge::{GaugeAlignment, SignedPerm, align_gauge};
pub use lean_probe::lean_hidden_candidates;
pub use lift::{plan_edits, plan_edits_detailed};
pub use row::{
    RowCheck, RowConstraint, RowSolution, RowSolveOptions, RowSolveOutcome, row_output,
    row_preactivation, solve_row, verify_row_checks,
};
pub use types::{EditPlan, PlanFailure, PlanFailureReason, PlanOptions, PlanOutcome, PlanStep};
pub(crate) use verify::compile_patch;
pub use verify::verify_plan;
