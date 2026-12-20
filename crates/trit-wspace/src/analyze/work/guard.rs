//! 全候选 / 复核 / 探针 / 行定位 / gauge 规范化的估计计算量护栏。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

/// 估计工作量上限：沿用 1e8 量级，挡住参数 × 样本 × 候选的放大。
pub(super) const MAX_WORK: u128 = 100_000_000;

/// 带标签的统一拒绝路径；`extra` 是附加计数（如候选数 / 探针行数）。
pub(super) fn check_labeled_work(
    label: &str,
    work: u128,
    params: u128,
    samples: usize,
    extra: Option<(&str, usize)>,
) -> Result<()> {
    if work > MAX_WORK {
        let tail = extra.map_or_else(String::new, |(name, count)| format!("，{name} {count}"));
        return Err(Error::Wire(format!(
            "{label}计算量 {work} 超过上限 {MAX_WORK}（参数量 {params}，样本数 {samples}{tail}）"
        )));
    }
    Ok(())
}

/// 在 `repair::candidates` 物化全部点编辑之前拒绝会导致内存/CPU 放大的大网络。
pub(crate) fn check_candidate_work(net: &Net, samples: usize, what: &str) -> Result<()> {
    let params = net.trit_count() as u128;
    let candidates = 2u128.saturating_mul(params);
    let work = candidates
        .saturating_mul(params)
        .saturating_mul(samples.max(1) as u128);
    let label = format!("{what}全候选筛选");
    check_labeled_work(&label, work, params, samples, None)
}

/// 先核对 oracle 架构，再做全候选筛选护栏；`samples` 为本次筛选使用的样本数。
pub(crate) fn prepare(net: &Net, oracle: &Oracle, samples: usize, what: &str) -> Result<()> {
    oracle.check_arch(net)?;
    check_candidate_work(net, samples, what)
}

/// 学习式特征表与候选打分：特征表前向 + 候选行提取的估计工作量。
#[rustfmt::skip]
pub(crate) fn prepare_learning(
    net: &Net,
    oracle: &Oracle,
    candidates: usize,
    what: &str,
) -> Result<()> {
    oracle.check_arch(net)?;
    let params = net.trit_count() as u128; let samples = oracle.len();
    let sample_count = samples.max(1) as u128; let cols = net.layers().iter().map(|layer| layer.cols()).max().unwrap_or(0) as u128;
    let work = sample_count
        .saturating_mul(params)
        .saturating_mul(4)
        .saturating_add(
            2u128
                .saturating_mul(candidates as u128)
                .saturating_mul(sample_count.saturating_add(cols)),
        );
    check_labeled_work(what, work, params, samples, Some(("候选数", candidates)))
}

/// 单样本解释里对 top 候选的整验证集复核：候选数 × 样本数 × 参数量。
pub(crate) fn check_review_work(
    net: &Net,
    candidates: usize,
    samples: usize,
    what: &str,
) -> Result<()> {
    let params = net.trit_count() as u128;
    let work = (candidates as u128)
        .saturating_mul(samples.max(1) as u128)
        .saturating_mul(params);
    check_labeled_work(what, work, params, samples, Some(("候选数", candidates)))
}

/// 行探针：基线 1 次前向 + 每行清零/取反 2 次前向；自适应分支再加最多 8 行 pilot。
pub(crate) fn check_probe_work(
    net: &Net,
    oracle: &Oracle,
    budget: usize,
    adaptive: bool,
) -> Result<()> {
    let params = net.trit_count() as u128;
    let rows: usize = net.layers().iter().map(|layer| layer.rows()).sum();
    let bound = if budget == 0 || rows <= budget {
        rows
    } else if adaptive {
        let output_rows = net.layers().last().map_or(0, |layer| layer.rows());
        let remaining = budget.saturating_sub(output_rows.min(budget));
        let pilots = remaining.min(8).min(net.depth().saturating_sub(1));
        budget.min(rows).saturating_add(pilots)
    } else {
        budget.min(rows)
    };
    let samples = oracle.len();
    let work = (1u128 + 2u128.saturating_mul(bound as u128))
        .saturating_mul(samples.max(1) as u128)
        .saturating_mul(params);
    check_labeled_work("行探针", work, params, samples, Some(("探针行", bound)))
}

/// 行内定位：基线 1 次前向 + 每个探测位置的另外两个取值各 1 次整验证集前向。
pub(crate) fn check_localize_work(
    net: &Net,
    oracle: &Oracle,
    positions: usize,
    max_trits: usize,
) -> Result<()> {
    let params = net.trit_count() as u128;
    let probed = if max_trits == 0 || positions <= max_trits {
        positions
    } else {
        max_trits
    };
    let samples = oracle.len();
    let work = (1u128 + 2u128.saturating_mul(probed as u128))
        .saturating_mul(samples.max(1) as u128)
        .saturating_mul(params);
    check_labeled_work("行内定位", work, params, samples, Some(("位置数", probed)))
}

/// gauge 行规范化：冒泡排序的最坏比较量按 `rows² × (cols + 1)` 估计。
pub(crate) fn check_normalize_work(net: &Net) -> Result<()> {
    let mut work = 0u128;
    let mut rows_total = 0usize;
    for layer in net.layers().iter().take(net.depth().saturating_sub(1)) {
        let rows = layer.rows();
        rows_total = rows_total.saturating_add(rows);
        let r = rows as u128;
        let c = layer.cols() as u128 + 1;
        work = work.saturating_add(r.saturating_mul(r).saturating_mul(c));
    }
    if work > MAX_WORK {
        return Err(Error::Wire(format!(
            "gauge normalize 行排序计算量 {work} 超过上限 {MAX_WORK}（参数量 {}，行数 {rows_total}）",
            net.trit_count()
        )));
    }
    Ok(())
}
