//! 任务权重调优的评估次数与合并/验证工作量护栏。
//!
//! `tune_with` 的最坏评估次数是 `1 + rounds × 任务数 × 网格大小`；每次评估还要
//! 重新合并并跑一遍验证。公开入口在进入坐标下降前按上界估算，防止超大 `rounds`、
//! 网格或任务列表把 CPU 放大到不可控。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::task::TaskVector;

const MAX_TUNE_WORK: u128 = 100_000_000;

pub(super) fn check(
    base: &Net,
    tasks: &[TaskVector],
    rounds: usize,
    grid_len: usize,
    samples: usize,
) -> Result<()> {
    let params = base.trit_count() as u128;
    let rows: u128 = base.layers().iter().map(|l| l.rows() as u128).sum();
    let task_count = tasks.len() as u128;
    let entries: u128 = tasks
        .iter()
        .map(|t| (t.edits().len() + t.scales().len() + t.bias_f32().len()) as u128)
        .sum();
    let merge = params
        .saturating_add(rows.saturating_mul(task_count))
        .saturating_add(entries)
        .saturating_add(64);
    let eval = (samples as u128).saturating_mul(
        params
            .saturating_add(base.input_dim() as u128)
            .saturating_add(base.output_dim() as u128),
    );
    let per_eval = merge.saturating_add(eval);
    let max_evals = 1u128.saturating_add(
        (rounds as u128)
            .saturating_mul(task_count)
            .saturating_mul(grid_len as u128),
    );
    let work = max_evals.saturating_mul(per_eval);
    if work > MAX_TUNE_WORK {
        return Err(Error::Wire(format!(
            "任务权重调优估计计算量 {work} 超过上限 {MAX_TUNE_WORK}（最大评估次数 {max_evals}，任务数 {task_count}，网格 {grid_len}，参数量 {params}，样本数 {samples}）"
        )));
    }
    Ok(())
}
