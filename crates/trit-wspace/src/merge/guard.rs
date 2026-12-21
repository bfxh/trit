//! 隐藏层对齐的规模护栏，避免大形状网络触发二次方比较放大。

use crate::error::{Error, Result};
use crate::net::Layer;
pub(super) mod total;
const MAX_ALIGN_WORK: u128 = 100_000_000;

pub(super) fn check_work(layer: &Layer, index: usize) -> Result<()> {
    let rows = layer.rows() as u128;
    let cols = (layer.cols() as u128).saturating_add(1);
    let work = rows.saturating_mul(rows).saturating_mul(cols);
    if work > MAX_ALIGN_WORK {
        return Err(Error::Wire(format!(
            "隐藏层 {index} 对齐比较量 {work} 超过上限 {MAX_ALIGN_WORK}"
        )));
    }
    Ok(())
}
