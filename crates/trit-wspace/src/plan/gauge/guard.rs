//! gauge 对齐行匹配的工作量护栏：隐藏普通层逐目标行扫描源行是 O(rows² × cols)。

use crate::error::{Error, Result};
use crate::net::Net;

/// 行匹配估算上限：与 `merge::align` / `diff_exact` 对齐口径一致。
const MAX_GAUGE_WORK: u128 = 100_000_000;

pub(super) fn check(from: &Net, depth: usize) -> Result<()> {
    let mut work = 0u128;
    for layer in from.layers().iter().take(depth.saturating_sub(1)) {
        if layer.is_residual() {
            continue;
        }
        let rows = layer.rows() as u128;
        let cols = layer.cols() as u128;
        let layer_work = rows
            .saturating_mul(rows)
            .saturating_mul(cols.saturating_add(5));
        work = work.saturating_add(layer_work);
    }
    if work > MAX_GAUGE_WORK {
        return Err(Error::Wire(format!(
            "gauge 对齐行匹配估计工作量 {work} 超过上限 {MAX_GAUGE_WORK}"
        )));
    }
    Ok(())
}
