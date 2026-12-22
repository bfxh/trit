//! 标量 λ 批处理的规模护栏：逐项完整缩放并返回 JSON，工作量按网络格数乘 λ 数估计。

use crate::error::{Error, Result};
use crate::net::Net;

pub(crate) const MAX_SCAN_LAMBDAS: usize = 256;
const MAX_SCAN_WORK: u128 = 1_000_000;

pub(crate) fn check_scan_batch(base: &Net, count: usize) -> Result<()> {
    if count > MAX_SCAN_LAMBDAS {
        return Err(Error::Wire(format!(
            "任务缩放 λ 扫描数量 {count} 超过上限 {MAX_SCAN_LAMBDAS}"
        )));
    }
    let cells: u128 = base
        .layers()
        .iter()
        .map(|layer| (layer.rows() as u128).saturating_mul(layer.cols() as u128))
        .sum();
    let work = (count as u128).saturating_mul(cells.saturating_add(1));
    if work > MAX_SCAN_WORK {
        return Err(Error::Wire(format!(
            "任务缩放 λ 扫描估计工作量 {work} 超过上限 {MAX_SCAN_WORK}（λ 数 {count}，网络格数 {cells}）"
        )));
    }
    Ok(())
}
