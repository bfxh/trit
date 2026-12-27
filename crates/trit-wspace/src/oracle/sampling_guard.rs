//! 行为采样入口的规模护栏：在分配输入/输出或逐样本前向前拦截样本数与网络规模的乘积放大。

use crate::error::{Error, Result};
use crate::net::Net;

pub(crate) const MAX_SAMPLING_WORK: u128 = 5_000_000;

pub(crate) fn check(net: &Net, samples: usize, what: &str) -> Result<()> {
    let width = net.input_dim() as u128;
    let output = net.output_dim() as u128;
    let params = net.trit_count() as u128;
    let work =
        (samples as u128).saturating_mul(width.saturating_add(output).saturating_add(params));
    if work > MAX_SAMPLING_WORK {
        return Err(Error::Wire(format!(
            "{what}估计工作量 {work} 超过上限 {MAX_SAMPLING_WORK}（参数量 {params}，输入宽度 {width}，样本数 {samples}）"
        )));
    }
    Ok(())
}
