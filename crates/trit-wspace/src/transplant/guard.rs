//! 单元移植输出规模护栏：移植 k 行会在本层复制 k 行权重，并在下一层复制 k 列
//! 出边；公开入口在开始构造逐点 `Patch` 前按 k ×（本层列数 + 出边行数 + 2）估算。

use crate::error::{Error, Result};

const MAX_TRANSPLANT_WORK: u128 = 5_000_000;
#[rustfmt::skip] pub(crate) fn max_rows() -> usize { (MAX_TRANSPLANT_WORK / 3) as usize }
pub(super) fn check(selected_rows: usize, cols: usize, next_rows: usize) -> Result<()> {
    let rows = selected_rows as u128;
    let per_row = (cols as u128)
        .saturating_add(next_rows as u128)
        .saturating_add(2);
    let work = rows.saturating_mul(per_row);
    if work > MAX_TRANSPLANT_WORK {
        return Err(Error::Wire(format!(
            "单元移植输出估计计算量 {work} 超过上限 {MAX_TRANSPLANT_WORK}（移植行 {selected_rows}，列数 {cols}，出边行数 {next_rows}）"
        )));
    }
    Ok(())
}
