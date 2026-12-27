//! 低秩残差分解的计算量护栏：Jacobi 全分解是 `O(SWEEPS · min(rows, cols)³)`，
//! 再加 Gram 构造与两侧投影的 `O(rows · cols · min(rows, cols) + rows · cols · rank)`。

use crate::error::{Error, Result};

/// 估计计算量上限；保留 384 维（MiniLM 隐藏宽度）侧车，挡住 512 维以上的立方爆炸。
pub(super) const MAX_RESIDUAL_WORK: u128 = 2_000_000_000;

/// 截断 rank；`rank == 0` 返回 `None`，否则先做计算量校验再返回生效 rank。
pub(super) fn prepare(rows: usize, cols: usize, rank: usize) -> Result<Option<usize>> {
    let rank = rank.min(rows.min(cols));
    if rank == 0 {
        return Ok(None);
    }
    check(rows, cols, rank)?;
    Ok(Some(rank))
}

/// 在真正分配 Gram、残差与投影向量之前拒绝过大的分解任务。
pub(super) fn check(rows: usize, cols: usize, rank: usize) -> Result<()> {
    let n = rows.min(cols) as u128;
    let area = (rows as u128).saturating_mul(cols as u128);
    let sweeps = super::SWEEPS as u128;
    let work = sweeps
        .saturating_mul(n)
        .saturating_mul(n)
        .saturating_mul(n)
        .saturating_add(area.saturating_mul(n))
        .saturating_add(area.saturating_mul(rank as u128));
    if work > MAX_RESIDUAL_WORK {
        return Err(Error::Wire(format!(
            "低秩残差分解估计计算量 {work} 超过上限 {MAX_RESIDUAL_WORK}（{rows}×{cols}，rank {rank}）"
        )));
    }
    Ok(())
}
