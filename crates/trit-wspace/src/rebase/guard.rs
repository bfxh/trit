//! 三方重放逐编辑分类的计算量护栏。
//!
//! 点编辑接近 O(1)，但 `SetBias` 每次比较整层 `bias_f32`、冲突时还对整层做哈希；
//! 行操作每次比较/指纹整行；tile 操作每次复制并比较整个矩形。补丁条数乘上这些
//! 成本会在重复编辑或大形状网络上放大，进入分类循环前先估算并拦截。

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::Net;

const MAX_WORK: u128 = 100_000_000;

pub(super) fn check(base: &Net, patch: &Patch) -> Result<()> {
    let mut work = 0u128;
    for edit in patch.edits() {
        let cost = match *edit {
            Edit::SetBias { layer, .. } => {
                let rows = base.layer(layer).map_or(0, |l| l.rows()) as u128;
                rows.max(1).saturating_mul(4)
            }
            Edit::SwapRows { layer, .. } | Edit::NegateRow { layer, .. } => {
                let cols = base.layer(layer).map_or(0, |l| l.cols()) as u128;
                cols.max(1).saturating_mul(4)
            }
            Edit::SetTile { rows, cols, .. } | Edit::FillTile { rows, cols, .. } => (rows as u128)
                .saturating_mul(cols as u128)
                .saturating_mul(4),
            _ => 1,
        };
        work = work.saturating_add(cost);
    }
    if work > MAX_WORK {
        return Err(Error::Wire(format!(
            "三方重放逐编辑分类估计计算量 {work} 超过上限 {MAX_WORK}（补丁 {} 条）",
            patch.len()
        )));
    }
    Ok(())
}
