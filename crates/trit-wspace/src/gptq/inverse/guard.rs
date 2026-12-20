//! GPTQ 求逆计算量护栏与带检查的 `damped_inverse` 入口。

use crate::error::{Error, Result};

/// GPTQ 求逆与逐列补偿的估计计算量上限：`2·cols³ + rows·cols²`。
/// 保留 768 列（BERT-base 隐藏宽度）的离线量化，挡住 1024 列以上的立方爆炸。
const MAX_GPTQ_WORK: u128 = 2_000_000_000;

/// 在分配增广矩阵、做 Gauss-Jordan 求逆与全列补偿之前拒绝过大的工作。
pub(super) fn check_work(rows: usize, cols: usize) -> Result<()> {
    let n = cols as u128;
    let rows = rows as u128;
    let work = 2u128
        .saturating_mul(n)
        .saturating_mul(n)
        .saturating_mul(n)
        .saturating_add(rows.saturating_mul(n).saturating_mul(n));
    if work > MAX_GPTQ_WORK {
        return Err(Error::Wire(format!(
            "GPTQ 求逆与补偿估计计算量 {work} 超过上限 {MAX_GPTQ_WORK}（{rows}×{cols}）"
        )));
    }
    Ok(())
}

/// 先做计算量检查，再调用 `inverse.rs` 的原始 Gauss-Jordan 实现。
pub(crate) fn damped_inverse(hessian: &[f32], rows: usize, cols: usize) -> Result<Vec<f64>> {
    check_work(rows, cols)?;
    Ok(super::damped_inverse_raw(hessian, cols))
}
