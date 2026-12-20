//! 多任务合并（从 `task.rs` 拆出，控制单文件行数）。
//!
//! 投票/加权中位数/DARE 与 f32 偏置合并；`TaskVector` 本体在 [`mod@crate::task`]。

use std::collections::BTreeMap;

use crate::codec::checksum;
use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::Net;
use crate::task::TaskVector;
use crate::trit::Trit;

pub mod dare;
pub use dare::*;
mod bias;
pub(crate) use bias::apply_bias_f32;
use bias::merge_bias_f32;

/// 多任务合并：按坐标对目标 trit 投票（只算改过该坐标的任务）。
pub fn merge_tasks(base: &Net, tasks: &[TaskVector]) -> Result<Net> {
    let expected = checksum(base);
    if tasks.iter().any(|task| task.base != expected) {
        return Err(Error::Audit("任务向量的基准工件不一致".into()));
    }
    let mut votes: BTreeMap<(usize, usize, usize), Vec<Trit>> = BTreeMap::new();
    for task in tasks {
        for edit in task.edits() {
            match edit {
                Edit::SetTrit {
                    layer,
                    row,
                    col,
                    to,
                } => votes.entry((*layer, *row, *col)).or_default().push(*to),
                Edit::SetBias { layer, row, to } => votes
                    .entry((*layer, *row, usize::MAX))
                    .or_default()
                    .push(*to),
                _ => {}
            }
        }
    }
    let mut edits = Vec::new();
    for ((layer, row, col), targets) in votes {
        let current = current_value(base, layer, row, col)?;
        let sum: i32 = targets.iter().map(|target| i32::from(target.to_i8())).sum();
        let merged = if sum > 0 {
            Trit::Pos
        } else if sum < 0 {
            Trit::Neg
        } else if targets.iter().all(|target| *target == targets[0]) {
            targets[0]
        } else {
            current
        };
        if merged != current {
            edits.push(if col == usize::MAX {
                Edit::SetBias {
                    layer,
                    row,
                    to: merged,
                }
            } else {
                Edit::SetTrit {
                    layer,
                    row,
                    col,
                    to: merged,
                }
            });
        }
    }
    let mut scale_votes: BTreeMap<(usize, usize), Vec<f32>> = BTreeMap::new();
    for task in tasks {
        for (layer, row, value) in task.scales() {
            scale_votes.entry((*layer, *row)).or_default().push(*value);
        }
    }
    let mut scale_edits = Vec::new();
    for ((layer, row), mut values) in scale_votes {
        values.sort_by(f32::total_cmp);
        let merged = if values.len() % 2 == 1 {
            values[values.len() / 2]
        } else {
            let mid = values.len() / 2;
            crate::merge::midpoint(values[mid - 1], values[mid])
        };
        let current = base
            .layer(layer)
            .and_then(|layer| layer.scale(row))
            .ok_or(Error::OutOfBounds { layer, row, col: 0 })?;
        if merged.to_bits() != current.to_bits() {
            scale_edits.push(Edit::SetScale {
                layer,
                row,
                to: merged,
            });
        }
    }
    let mut net = base.clone();
    Patch::new(edits).apply(&mut net)?;
    Patch::new(scale_edits).apply(&mut net)?;
    let bias_f32 = merge_bias_f32(base, tasks, &vec![1.0; tasks.len()])?;
    copy_bias_f32(base, &mut net)?;
    apply_bias_f32(&mut net, &bias_f32)?;
    Ok(net)
}
/// 多任务加权合并：每个任务带一个权重，票和按权重累加。
///
/// `weights` 必须与 `tasks` 等长，每个权重是有限非负数；`0.0` 表示忽略该任务
/// （它的 trit/偏置票不进投票，scale 也不进统计）。权重全为 1 时与
/// [`merge_tasks`] 逐位一致。scale 用**加权中位数**：排序后取累计权重达到总权重
/// 一半处的值，恰好落在两个值之间时取平均（等权时退化为普通中位数）。
mod report;
pub use report::MergeReport;
mod trim;
pub use trim::*;

/// 多任务加权合并：返回网络（不带报告）。
pub fn merge_tasks_weighted(base: &Net, tasks: &[TaskVector], weights: &[f32]) -> Result<Net> {
    validate_weights(tasks.len(), weights)?;
    merge_weighted(base, tasks, weights, &TrimOptions::default()).map(|(net, _)| net)
}

/// 多任务加权合并：同时返回投票/平票/忽略等统计。
pub fn merge_tasks_weighted_report(
    base: &Net,
    tasks: &[TaskVector],
    weights: &[f32],
) -> Result<(Net, MergeReport)> {
    validate_weights(tasks.len(), weights)?;
    merge_weighted(base, tasks, weights, &TrimOptions::default())
}
/// 把 f32 偏置整层复制到另一个同架构网络（应用 SetBias 清空层后恢复基准幅度）。
pub(crate) fn copy_bias_f32(from: &Net, to: &mut Net) -> Result<()> {
    for (index, source) in from.layers().iter().enumerate() {
        let target = to
            .layer(index)
            .ok_or(Error::OutOfBounds {
                layer: index,
                row: 0,
                col: 0,
            })?
            .clone();
        *to.layer_mut(index) = target.with_bias_f32(source.bias_f32().to_vec())?;
    }
    Ok(())
}
pub(crate) fn validate_weights(task_count: usize, weights: &[f32]) -> Result<()> {
    if weights.len() != task_count {
        return Err(Error::Shape {
            what: "weights",
            expected: task_count,
            got: weights.len(),
        });
    }
    for (index, weight) in weights.iter().enumerate() {
        if !weight.is_finite() || *weight < 0.0 {
            return Err(Error::InvalidWeight {
                index,
                weight: *weight,
            });
        }
    }
    Ok(())
}
pub(super) fn merge_weighted(
    base: &Net,
    tasks: &[TaskVector],
    weights: &[f32],
    trim: &TrimOptions,
) -> Result<(Net, MergeReport)> {
    let base_checksum = checksum(base);
    if tasks.iter().any(|task| task.base != base_checksum) {
        return Err(Error::Audit("任务向量的基准工件不一致".into()));
    }
    let ignored_tasks = weights.iter().filter(|weight| **weight == 0.0).count();
    let mut votes: BTreeMap<(usize, usize, usize), Vec<(Trit, f64)>> = BTreeMap::new();
    for (task, weight) in tasks.iter().zip(weights) {
        let weighted = f64::from(*weight);
        if weighted == 0.0 {
            continue;
        }
        for edit in task.edits() {
            match edit {
                Edit::SetTrit {
                    layer,
                    row,
                    col,
                    to,
                } => votes
                    .entry((*layer, *row, *col))
                    .or_default()
                    .push((*to, weighted)),
                Edit::SetBias { layer, row, to } => votes
                    .entry((*layer, *row, usize::MAX))
                    .or_default()
                    .push((*to, weighted)),
                _ => {}
            }
        }
    }
    let voted = votes.len();
    let mut ties = 0usize;
    let mut dropped = 0usize;
    let mut weighted_edits = Vec::new();
    for ((layer, row, col), mut targets) in votes {
        let current = current_value(base, layer, row, col)?;
        let sum = trim::trim_and_sum(&mut targets, current, trim);
        if targets.is_empty() {
            dropped += 1;
            continue;
        }
        if trim.margin > 0.0 && sum.abs() < trim.margin {
            dropped += 1;
            continue;
        }
        let merged = if sum > 0.0 {
            Trit::Pos
        } else if sum < 0.0 {
            Trit::Neg
        } else if targets.iter().all(|(target, _)| *target == targets[0].0) {
            targets[0].0
        } else {
            ties += 1;
            current
        };
        if merged != current {
            weighted_edits.push(if col == usize::MAX {
                Edit::SetBias {
                    layer,
                    row,
                    to: merged,
                }
            } else {
                Edit::SetTrit {
                    layer,
                    row,
                    col,
                    to: merged,
                }
            });
        }
    }
    let changed = weighted_edits.len();
    let mut scale_votes: BTreeMap<(usize, usize), Vec<(f32, f64)>> = BTreeMap::new();
    for (task, weight) in tasks.iter().zip(weights) {
        if *weight == 0.0 {
            continue;
        }
        for (layer, row, value) in task.scales() {
            scale_votes
                .entry((*layer, *row))
                .or_default()
                .push((*value, f64::from(*weight)));
        }
    }
    let mut scales = Vec::new();
    for ((layer, row), items) in scale_votes {
        let Some(merged_scale) = weighted_median(items) else {
            continue;
        };
        let current = base
            .layer(layer)
            .and_then(|layer| layer.scale(row))
            .ok_or(Error::OutOfBounds { layer, row, col: 0 })?;
        if merged_scale.to_bits() != current.to_bits() {
            scales.push(Edit::SetScale {
                layer,
                row,
                to: merged_scale,
            });
        }
    }
    let scale_rows = scales.len();
    let mut net = base.clone();
    Patch::new(weighted_edits).apply(&mut net)?;
    Patch::new(scales).apply(&mut net)?;
    let bias_f32 = merge_bias_f32(base, tasks, weights)?;
    copy_bias_f32(base, &mut net)?;
    apply_bias_f32(&mut net, &bias_f32)?;
    Ok((
        net,
        MergeReport {
            tasks: tasks.len(),
            ignored_tasks,
            voted,
            ties,
            changed,
            scale_rows,
            dropped,
        },
    ))
}
fn weighted_median(mut items: Vec<(f32, f64)>) -> Option<f32> {
    items.retain(|(_, weight)| *weight > 0.0);
    if items.is_empty() {
        return None;
    }
    items.sort_by(|a, b| a.0.total_cmp(&b.0));
    let total: f64 = items.iter().map(|(_, weight)| *weight).sum();
    let half = total * 0.5;
    let mut cumulative = 0.0;
    for (index, (value, weight)) in items.iter().enumerate() {
        let next = cumulative + *weight;
        if next > half {
            return Some(*value);
        }
        if next == half {
            if let Some((next_value, _)) = items.get(index + 1) {
                return Some(crate::merge::midpoint(*value, *next_value));
            }
            return Some(*value);
        }
        cumulative = next;
    }
    items.last().map(|(value, _)| *value)
}
fn current_value(base: &Net, layer: usize, row: usize, col: usize) -> Result<Trit> {
    let target = base
        .layer(layer)
        .ok_or(Error::OutOfBounds { layer, row, col: 0 })?;
    if row >= target.rows() {
        return Err(Error::OutOfBounds { layer, row, col: 0 });
    }
    let value = if col == usize::MAX {
        target.bias_trit(row)
    } else if col < target.cols() {
        target.trit(row, col)
    } else {
        None
    };
    value.ok_or(Error::OutOfBounds {
        layer,
        row,
        col: col.min(target.cols()),
    })
}
