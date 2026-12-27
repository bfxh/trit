//! 补丁应用 / 撤销累计工作量护栏（拆自 `edit/guard.rs`，守住模块预算）。

use crate::error::{Error, Result};
use crate::net::Net;

use super::super::Edit;

const MAX_PATCH_APPLY_WORK: u128 = 100_000_000;

/// 逐条累计补丁应用/撤销的实际循环与快照工作量，挡住合法大 tile/行操作重复放大。
pub(super) fn check_apply(net: &Net, edits: &[Edit]) -> Result<()> {
    let mut work = 0_u128;
    for edit in edits {
        let one = match *edit {
            Edit::SetTrit { .. } | Edit::SetScale { .. } | Edit::SetBias { .. } => 1,
            Edit::SwapRows { layer, .. } => net.layer(layer).map_or(1, |l| l.cols() as u128),
            Edit::NegateRow { layer, .. } => net
                .layer(layer)
                .map_or(1, |l| (l.cols() as u128).saturating_add(1)),
            Edit::SetTile { rows, cols, .. } | Edit::FillTile { rows, cols, .. } => (rows as u128)
                .saturating_mul(cols as u128)
                .saturating_mul(2),
        };
        work = work.saturating_add(one).saturating_add(1);
    }
    if work > MAX_PATCH_APPLY_WORK {
        return Err(Error::Wire(format!(
            "补丁应用估计工作量 {work} 超过上限 {MAX_PATCH_APPLY_WORK}"
        )));
    }
    Ok(())
}
