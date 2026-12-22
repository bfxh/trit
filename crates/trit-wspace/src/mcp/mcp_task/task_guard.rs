//! MCP 任务批处理护栏：解析任务数组前限制条数与累计估算工作量，挡住
//! 32 MiB 请求里重复 `w:` 缓存引用放大成海量网络克隆 / 整网差分。

use crate::Net;

pub(super) const MAX_TASK_ITEMS: usize = 1024;
const MAX_TASK_WORK: u128 = 100_000_000;

#[rustfmt::skip] pub(super) fn check_count(tasks: usize) -> Result<(), String> { if tasks > MAX_TASK_ITEMS { return Err(format!("tasks 数量 {tasks} 超过上限 {MAX_TASK_ITEMS}")); } Ok(()) }

pub(super) fn check_batch(base: &Net, tasks: usize, aligned: bool) -> Result<(), String> {
    check_count(tasks)?;
    let hidden = base.depth().saturating_sub(1);
    let mut candidates = 0_u128;
    let mut total_area = 0_u128;
    let mut greedy = 0_u128;
    for (index, layer) in base.layers().iter().enumerate() {
        let rows = layer.rows() as u128;
        let cols = layer.cols() as u128;
        let area = rows.saturating_mul(cols);
        total_area = total_area.saturating_add(area);
        candidates = candidates.saturating_add(area.saturating_add(rows.saturating_mul(2)));
        if aligned && index < hidden {
            greedy = greedy.saturating_add(
                rows.saturating_mul(rows)
                    .saturating_mul(cols.saturating_add(1)),
            );
        }
    }
    let align = if aligned {
        (hidden as u128)
            .saturating_mul(total_area)
            .saturating_add(greedy)
    } else {
        0
    };
    let per_task = candidates.saturating_add(align);
    let work = per_task.saturating_mul(tasks as u128);
    if work > MAX_TASK_WORK {
        return Err(format!(
            "任务批量估计工作量 {work} 超过上限 {MAX_TASK_WORK}（任务 {tasks}，单任务 {per_task}）"
        ));
    }
    Ok(())
}
