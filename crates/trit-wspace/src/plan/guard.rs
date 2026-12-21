//! 计划搜索公开入口护栏：验证集前向与隐藏候选全量评分的工作量上限。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

const MAX_CANDIDATE_WORK: u128 = 100_000_000;

/// 校验架构并拦截超过采样护栏的验证集前向。
pub(super) fn check_sampling(net: &Net, oracle: &Oracle) -> Result<()> {
    oracle.check_arch(net)?;
    crate::oracle::sampling_guard::check(net, oracle.len(), "编辑计划搜索")
}

/// 隐藏候选会为每个隐藏行、每个失配变体逐样本重放上层前向。
pub(super) fn check_candidates(net: &Net, samples: usize, mismatches: usize) -> Result<()> {
    let hidden_rows: u128 = net
        .layers()
        .iter()
        .take(net.depth().saturating_sub(1))
        .map(|layer| layer.rows() as u128)
        .sum();
    let patterns = (mismatches as u128).saturating_mul(2).saturating_add(2);
    let params = net.trit_count() as u128;
    let work = hidden_rows
        .saturating_mul(patterns)
        .saturating_mul(samples as u128)
        .saturating_mul(params);
    if work > MAX_CANDIDATE_WORK {
        return Err(Error::Wire(format!(
            "编辑计划隐藏候选评分估计工作量 {work} 超过上限 {MAX_CANDIDATE_WORK}（隐藏行 {hidden_rows}，失配 {mismatches}，样本 {samples}）"
        )));
    }
    Ok(())
}
