//! DARE 任务合并辅助：rate 统一校验与零权重任务的跳过过滤。

use crate::edit::Edit;
use crate::error::{Error, Result};
use crate::task::TaskVector;

pub(super) fn validate_rate(rate: f32) -> Result<()> {
    if !rate.is_finite() || !(0.0..1.0).contains(&rate) {
        return Err(Error::InvalidRate { rate });
    }
    Ok(())
}

/// 对单个任务做坐标级 DARE 稀疏化；零权重任务完全不参与，直接返回空向量。
pub(super) fn sparse_task(
    task: &TaskVector,
    weight: f32,
    child_seed: u64,
    rate: f32,
    dropped: &mut usize,
) -> TaskVector {
    if weight == 0.0 {
        return task.empty();
    }
    let edits: Vec<Edit> = task
        .edits()
        .iter()
        .filter(|edit| match edit {
            Edit::SetTrit {
                layer, row, col, ..
            } => crate::dare::keep(child_seed, *layer, *row, *col, rate),
            Edit::SetBias { layer, row, .. } => {
                crate::dare::keep(child_seed, *layer, *row, usize::MAX, rate)
            }
            _ => true,
        })
        .cloned()
        .collect();
    *dropped += task.edits().len() - edits.len();
    TaskVector {
        base: task.base,
        edits,
        scales: task.scales().to_owned(),
        bias_f32: task.bias_f32().to_vec(),
    }
}
