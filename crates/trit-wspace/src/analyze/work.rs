//! 全候选筛选的计算量护栏（从 `analyze.rs` 拆出，守住行数预算）。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

/// 全候选筛选的估计工作量上限：候选数（每个三值位置 2 条）× 单次克隆/前向规模 × 样本数。
const MAX_CANDIDATE_SCREEN_WORK: u128 = 100_000_000;

/// 在 `repair::candidates` 物化全部点编辑之前拒绝会导致内存/CPU 放大的大网络。
pub(crate) fn check_candidate_work(net: &Net, samples: usize, what: &str) -> Result<()> {
    let params = net.trit_count() as u128;
    let candidates = 2u128.saturating_mul(params);
    let work = candidates
        .saturating_mul(params)
        .saturating_mul(samples.max(1) as u128);
    if work > MAX_CANDIDATE_SCREEN_WORK {
        return Err(Error::Wire(format!(
            "{what}全候选筛选计算量 {work} 超过上限 {MAX_CANDIDATE_SCREEN_WORK}（参数量 {params}，样本数 {samples}）"
        )));
    }
    Ok(())
}

/// 先核对 oracle 架构，再做全候选筛选护栏；`samples` 为本次筛选使用的样本数。
pub(crate) fn prepare(net: &Net, oracle: &Oracle, samples: usize, what: &str) -> Result<()> {
    oracle.check_arch(net)?;
    check_candidate_work(net, samples, what)
}
