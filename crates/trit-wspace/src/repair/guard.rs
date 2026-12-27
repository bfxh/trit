//! 修补搜索的计算量护栏（全候选筛选、BFS、半径 2 与束搜索）。

use crate::edit::Edit;
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

use super::scope::scoped_candidates;
use super::{RepairOptions, State};

const MAX_WORK: u128 = 100_000_000;

fn over(label: &str, work: u128, params: u128, samples: usize, tail: &str) -> Error {
    Error::Wire(format!(
        "{label}计算量 {work} 超过上限 {MAX_WORK}（参数量 {params}，样本数 {samples}{tail}）"
    ))
}

fn candidate_count(net: &Net, options: &RepairOptions) -> usize {
    match &options.scope {
        None => net.trit_count().saturating_mul(2),
        Some(scope) => {
            let mut count = scope.len();
            if options.row_ops {
                let mut rows = std::collections::BTreeSet::new();
                for edit in scope {
                    if let Edit::SetTrit { layer, row, .. } = edit {
                        rows.insert((*layer, *row));
                    }
                }
                for (layer, row) in rows {
                    count = count.saturating_add(1);
                    if net.layer(layer).is_some_and(|weights| {
                        row.checked_add(1).is_some_and(|next| next < weights.rows())
                    }) {
                        count = count.saturating_add(1);
                    }
                }
            }
            count
        }
    }
}

/// 在所有候选编辑物化之前检查筛选/种子内存工作量，返回参数量。
pub(super) fn check_candidates(
    net: &Net,
    oracle: &Oracle,
    options: &RepairOptions,
) -> Result<usize> {
    let params = net.trit_count();
    let params_work = params as u128;
    let samples = oracle.len().max(1) as u128;
    let candidates = candidate_count(net, options) as u128;
    let work = candidates
        .saturating_mul(params_work)
        .saturating_mul(samples)
        .saturating_mul(2);
    if work > MAX_WORK {
        let tail = format!("，候选数 {candidates}");
        return Err(over(
            "精确修补全候选筛选",
            work,
            params_work,
            oracle.len(),
            &tail,
        ));
    }
    Ok(params)
}

/// 构造 BFS 候选并按状态空间 × 候选 × 样本 × 参数估算工作量。
pub(super) fn bfs_candidates(
    net: &Net,
    oracle: &Oracle,
    options: &RepairOptions,
) -> Result<Vec<Edit>> {
    let candidates = scoped_candidates(net, options);
    let params_raw = net.trit_count();
    let params = params_raw as u128;
    let samples = oracle.len().max(1) as u128;
    let depth = options.max_edits.min(params_raw) as u32;
    let branching = (candidates.len() as u128).saturating_pow(depth);
    let space = 3u128.pow(params_raw as u32);
    let states = space.min(branching).min(options.exhaustive_states as u128);
    let work = states
        .saturating_mul(candidates.len() as u128)
        .saturating_mul(samples)
        .saturating_mul(params)
        .saturating_mul(2);
    if work > MAX_WORK {
        let tail = format!("，状态数 {states}，候选数 {}", candidates.len());
        return Err(over("精确修补 BFS 搜索", work, params, oracle.len(), &tail));
    }
    Ok(candidates)
}

/// 半径 2 穷举资格：预算内且枚举工作量未超上限；否则返回 `false`（跳过）。
pub(super) fn exhaustive_pairs(
    net: &Net,
    oracle: &Oracle,
    options: &RepairOptions,
    candidates: &[Edit],
) -> Result<bool> {
    let len = candidates.len();
    let Some(square) = len.checked_mul(len) else {
        return Ok(false);
    };
    if options.max_edits < 2 || square > options.exhaustive_pairs {
        return Ok(false);
    }
    let pairs = len.saturating_mul(len.saturating_sub(1)) / 2;
    let params = net.trit_count() as u128;
    let samples = oracle.len().max(1) as u128;
    let work = (pairs as u128)
        .saturating_mul(samples)
        .saturating_mul(params)
        .saturating_mul(2);
    if work > MAX_WORK {
        let tail = format!("，候选数 {len}");
        return Err(over(
            "精确修补半径二穷举",
            work,
            params,
            oracle.len(),
            &tail,
        ));
    }
    Ok(true)
}

/// 束搜索排序前检查 深度 × 束宽 × 候选 × 样本 × 参数 的最坏工作量。
pub(super) fn beam_seeds(
    seeds: &mut [State],
    net: &Net,
    oracle: &Oracle,
    options: &RepairOptions,
    candidates: usize,
) -> Result<()> {
    let depth = options.max_edits.saturating_sub(1) as u128;
    let beam = options.beam_width.max(1) as u128;
    let params = net.trit_count() as u128;
    let samples = oracle.len().max(1) as u128;
    let work = depth
        .saturating_mul(beam)
        .saturating_mul(candidates as u128)
        .saturating_mul(samples)
        .saturating_mul(params)
        .saturating_mul(2);
    if work > MAX_WORK {
        let tail = format!("，候选数 {candidates}，深度 {depth}，束宽 {beam}");
        return Err(over("精确修补束搜索", work, params, oracle.len(), &tail));
    }
    seeds.sort_by(super::rank);
    Ok(())
}
