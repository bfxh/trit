//! 多任务 `bias_f32` 合并的行 × 参与任务工作量护栏。
//!
//! `merge_bias_f32` 会为每一行遍历所有非零权重任务。任务列表或网络行数任意
//! 增大时乘积可达数亿次，进入索引与逐行循环前按上界拦截。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::task::TaskVector;

const MAX_WORK: u128 = 100_000_000;

pub(super) fn check(base: &Net, tasks: &[TaskVector], weights: &[f32]) -> Result<()> {
    let rows: u128 = base.layers().iter().map(|l| l.rows() as u128).sum();
    let active = weights.iter().filter(|w| **w != 0.0).count() as u128;
    let entries: u128 = tasks.iter().map(|t| t.bias_f32().len() as u128).sum();
    let work = rows.saturating_mul(active).saturating_add(entries);
    if work > MAX_WORK {
        return Err(Error::Wire(format!(
            "多任务 f32 偏置合并估计计算量 {work} 超过上限 {MAX_WORK}（行数 {rows}，参与任务 {active}，偏置条目 {entries}）"
        )));
    }
    Ok(())
}
