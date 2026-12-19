//! `LowRankResidual` 行修正量的边界安全入口。

use super::LowRankResidual;

/// 行号越界或乘法溢出时返回 0，避免公开方法在手工行号上 panic。
pub(super) fn correction(sidecar: &LowRankResidual, row: usize, projections: &[f32]) -> f64 {
    let start = row.checked_mul(sidecar.capacity);
    let line = start
        .and_then(|start| start.checked_add(sidecar.rank).map(|end| (start, end)))
        .and_then(|(start, end)| sidecar.u.get(start..end))
        .unwrap_or(&[]);
    line.iter()
        .zip(projections)
        .map(|(&u, &p)| f64::from(u) * f64::from(p))
        .sum()
}
