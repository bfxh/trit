//! 行内定位批量复核的累计工作量护栏：按选中行上界 × 单行成本估算。
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

const MAX_WORK: u128 = 100_000_000;

pub(super) fn check(
    net: &Net,
    oracle: &Oracle,
    row_budget: usize,
    top_rows: usize,
    max_trits: usize,
) -> Result<()> {
    oracle.check_arch(net)?;
    let params = net.trit_count() as u128;
    let samples = oracle.len();
    let total_rows: usize = net.layers().iter().map(|layer| layer.rows()).sum();
    let available = if row_budget == 0 {
        total_rows
    } else {
        row_budget.min(total_rows)
    };
    let rows = if top_rows == 0 {
        available
    } else {
        top_rows.min(available)
    };
    let max_cols = net
        .layers()
        .iter()
        .map(|layer| layer.cols())
        .max()
        .unwrap_or(0);
    let positions = max_cols.saturating_add(1);
    let probed = if max_trits == 0 || positions <= max_trits {
        positions
    } else {
        max_trits
    };
    let work = (rows as u128)
        .saturating_mul(1u128.saturating_add(2u128.saturating_mul(probed as u128)))
        .saturating_mul(samples.max(1) as u128)
        .saturating_mul(params);
    if work > MAX_WORK {
        return Err(Error::Wire(format!(
            "行内定位批量复核计算量 {work} 超过上限 {MAX_WORK}（参数量 {params}，样本数 {samples}，行数 {rows}）"
        )));
    }
    Ok(())
}
