//! 残基表的定序。重排要重建整张表，但重建用的两条 `Vec` 和下标数组都不必每节点重新
//! 分配：它们从 `Scratch` 借，排完直接与表本身交换所有权，旧缓冲留在 `Scratch` 里下次再用。
//!
//! 这一步只在 `residue` 末尾调用，表还是私有的，交换之后表的内容与原实现逐位相同。

use super::Table;
use super::scratch::Scratch;

/// 把 `table` 排成切片字典序（第 0 段的占位不动），缓冲走 `Scratch` 复用。
pub(super) fn canonicalize(table: &mut Table, scratch: &mut Scratch) {
    let Scratch {
        order,
        sort_lits,
        sort_starts,
        ..
    } = scratch;
    order.clear();
    order.extend(1..=table.len());
    order.sort_by(|&left, &right| table.clause(left).cmp(table.clause(right)));
    sort_lits.clear();
    sort_starts.clear();
    // 重排会重建整张表，第 0 段的占位必须一起重建：少写一个 0 就等于把第一条
    // 真实子句当成占位丢掉（实测症状是计数偏大，被 cnf_fuzz 的穷举对拍当场抓住）。
    sort_starts.extend([0u32, 0u32]);
    for &segment in order.iter() {
        sort_lits.extend_from_slice(table.clause(segment));
        sort_starts.push(sort_lits.len() as u32);
    }
    std::mem::swap(&mut table.lits, sort_lits);
    std::mem::swap(&mut table.starts, sort_starts);
}
