//! 证明携带的权重编辑计划。
//!
//! 这一层把三件事串起来：
//! 1. [`gauge`]：先把隐藏单元的有符号置换（含残差层耦合）对齐，避免把重参数化误记成编辑；
//! 2. [`row`]：把一行三值权重的“修好哪些样本、保住哪些样本”化成整数 margin 不等式，
//!    用分支定界求最小改动；
//! 3. 计划：从输出层开始求解，解不动时向隐藏层回推，最终编译成事务性的 [`Patch`]；
//!    每个步骤带逐样本的 [`RowCheck`] 记录，[`verify_plan`] 只靠整数算术复核。

pub mod gauge;
pub mod row;

mod candidates;
mod lean_probe;
mod lift;
mod types;
use crate::edit::{Edit, Patch};
pub use gauge::{GaugeAlignment, SignedPerm, align_gauge};
pub use lean_probe::lean_hidden_candidates;
pub use lift::{plan_edits, plan_edits_detailed};
pub use row::{
    RowCheck, RowConstraint, RowSolution, RowSolveOptions, RowSolveOutcome, row_output,
    row_preactivation, solve_row, verify_row_checks,
};
pub use types::{EditPlan, PlanFailure, PlanFailureReason, PlanOptions, PlanOutcome, PlanStep};

/// 由步骤重新编译补丁（校验器也用它比对 `EditPlan::patch`）。
pub(crate) fn compile_patch(steps: &[PlanStep]) -> Patch {
    let mut edits = Vec::new();
    for step in steps {
        for (col, (&before, &after)) in step
            .before_weights
            .iter()
            .zip(&step.after_weights)
            .enumerate()
        {
            if before != after {
                edits.push(Edit::SetTrit {
                    layer: step.layer,
                    row: step.row,
                    col,
                    to: after,
                });
            }
        }
        if step.before_bias != step.after_bias {
            edits.push(Edit::SetBias {
                layer: step.layer,
                row: step.row,
                to: step.after_bias,
            });
        }
    }
    Patch::new(edits)
}

/// 复核一个编辑计划：补丁可事务应用、步骤与网络一致、每条行记录成立、最终命中 oracle。
pub fn verify_plan(
    net: &crate::net::Net,
    oracle: &crate::oracle::Oracle,
    plan: &EditPlan,
) -> crate::error::Result<bool> {
    oracle.check_arch(net)?;
    if compile_patch(&plan.steps) != plan.patch {
        return Ok(false);
    }
    let mut trial = net.clone();
    if plan.patch.apply(&mut trial).is_err() {
        return Ok(false);
    }
    let mut seen = Vec::new();
    for step in &plan.steps {
        if step.layer >= net.depth() || seen.contains(&(step.layer, step.row)) {
            return Ok(false);
        }
        seen.push((step.layer, step.row));
        let original = match net.layer(step.layer) {
            Some(layer) => layer,
            None => return Ok(false),
        };
        if step.row >= original.rows() {
            return Ok(false);
        }
        let before = match original.row(step.row) {
            Some(row) => row.to_vec(),
            None => return Ok(false),
        };
        if before != step.before_weights
            || original.bias_trit(step.row) != Some(step.before_bias)
            || step.after_weights.len() != original.cols()
        {
            return Ok(false);
        }
        let after = match trial.layer(step.layer) {
            Some(layer) => layer,
            None => return Ok(false),
        };
        if after.row(step.row) != Some(step.after_weights.as_slice())
            || after.bias_trit(step.row) != Some(step.after_bias)
        {
            return Ok(false);
        }
        let changed = step
            .before_weights
            .iter()
            .zip(&step.after_weights)
            .filter(|(a, b)| a != b)
            .count()
            + usize::from(step.before_bias != step.after_bias);
        if changed != step.changed {
            return Ok(false);
        }
        if !verify_row_checks(
            after,
            step.row,
            &step.after_weights,
            step.after_bias,
            &step.checks,
        )? {
            return Ok(false);
        }
    }
    oracle.exact(&trial)
}
