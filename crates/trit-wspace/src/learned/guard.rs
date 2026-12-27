//! 学习式全点打分的输出候选上限：在物化全部候选前拒绝内存放大。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

const MAX_LEARNED_OUTPUT: u128 = 1_000_000;

pub(super) fn check_output(net: &Net, oracle: &Oracle, what: &str) -> Result<()> {
    oracle.check_arch(net)?;
    let params = net.trit_count() as u128;
    let candidates = params.saturating_mul(2);
    if candidates > MAX_LEARNED_OUTPUT {
        return Err(Error::Wire(format!(
            "{what}输出候选 {candidates} 超过上限 {MAX_LEARNED_OUTPUT}（参数量 {params}）"
        )));
    }
    Ok(())
}
