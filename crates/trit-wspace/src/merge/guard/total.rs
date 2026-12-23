//! 对齐全过程的累计工作量：每层排列都会克隆整个网络，隐藏层越多放大越明显。

use crate::error::{Error, Result};
use crate::net::Net;

use super::MAX_ALIGN_WORK;

pub(in crate::merge) fn check(net: &Net) -> Result<()> {
    let hidden = net.depth().saturating_sub(1);
    let (total_area, greedy): (u128, u128) =
        net.layers()
            .iter()
            .enumerate()
            .fold((0, 0), |(area, greedy), (index, layer)| {
                let rows = layer.rows() as u128;
                let cols = layer.cols() as u128;
                let cell = rows.saturating_mul(cols);
                let cost = if index < hidden {
                    rows.saturating_mul(rows)
                        .saturating_mul(cols.saturating_add(1))
                } else {
                    0
                };
                (area.saturating_add(cell), greedy.saturating_add(cost))
            });
    let clones = hidden.saturating_add(1) as u128;
    let work = clones.saturating_mul(total_area).saturating_add(greedy);
    if MAX_ALIGN_WORK < work {
        return Err(Error::Wire(format!(
            "隐藏层对齐累计工作量 {work} 超过上限 {MAX_ALIGN_WORK}（隐藏层 {hidden}，总权重面积 {total_area}）"
        )));
    }
    Ok(())
}
