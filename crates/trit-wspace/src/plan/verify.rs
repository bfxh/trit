//! 编辑计划的补丁编译与独立复核（从 `plan/mod.rs` 拆出，控制单文件行数）。

use std::collections::HashSet;

use crate::edit::{Edit, Patch};
use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;

use super::row::verify_row_checks;
use super::types::{EditPlan, PlanStep};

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
pub fn verify_plan(net: &Net, oracle: &Oracle, plan: &EditPlan) -> Result<bool> {
    oracle.check_arch(net)?;
    if compile_patch(&plan.steps) != plan.patch {
        return Ok(false);
    }
    let mut trial = net.clone();
    if plan.patch.apply(&mut trial).is_err() {
        return Ok(false);
    }
    let mut seen = HashSet::new();
    for step in &plan.steps {
        if step.layer >= net.depth() || !seen.insert((step.layer, step.row)) {
            return Ok(false);
        }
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
