//! 双/三编辑组合枚举的估计工作量护栏（组合数 × 样本数 × 参数量）。

use crate::error::{Error, Result};
use crate::net::Net;

const MAX_WORK: u128 = 100_000_000;

/// 在进入组合枚举循环前拒绝组合数放大的调用。
pub(crate) fn check_combination_work(
    net: &Net,
    combinations: usize,
    samples: usize,
    what: &str,
) -> Result<()> {
    let params = net.trit_count() as u128;
    let work = (combinations as u128)
        .saturating_mul(samples.max(1) as u128)
        .saturating_mul(params);
    let label = format!("{what}组合枚举");
    if work > MAX_WORK {
        return Err(Error::Wire(format!(
            "{label}计算量 {work} 超过上限 {MAX_WORK}（参数量 {params}，样本数 {samples}，组合数 {combinations}）"
        )));
    }
    Ok(())
}
