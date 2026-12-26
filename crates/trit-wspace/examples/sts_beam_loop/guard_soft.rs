//! 保持集软惩罚与分级 margin 风险评分（硬约束之外的扩展）。

use crate::guard::GuardSet;
use crate::math::{predicted_positive, sign};

/// 软保持集分数的边界缓冲：cos 距判决阈值小于该值的 guard pair 会被计风险。
const MARGIN_BUFFER: f64 = 0.05;

fn pair_risk(dot: i64, na2: i64, nb2: i64, want: bool, threshold: f64) -> f64 {
    let denom = ((na2 as f64) * (nb2 as f64)).sqrt();
    let cos = if denom > 0.0 { dot as f64 / denom } else { 0.0 };
    let margin = if want {
        cos - threshold
    } else {
        threshold - cos
    };
    (MARGIN_BUFFER - margin).max(0.0)
}
pub(crate) fn risk_sum(guard: &GuardSet) -> f64 {
    let threshold = guard.threshold_sq.sqrt();
    (0..guard.pairs.len())
        .map(|k| {
            pair_risk(
                guard.dots[k],
                guard.na2[k],
                guard.nb2[k],
                guard.pairs[k].2,
                threshold,
            )
        })
        .sum()
}

/// 返回候选编辑后的（保持集判错数，分级 margin 风险总和）。
#[allow(clippy::too_many_arguments)]
pub(crate) fn soft_terms_after(
    guard: &GuardSet,
    parent_risk: f64,
    pre: &[i32],
    xi: &[Vec<i8>],
    width: usize,
    row: usize,
    col: usize,
    delta: i32,
) -> (usize, f64) {
    let threshold = guard.threshold_sq.sqrt();
    let mut regressed = 0usize;
    let mut risk_sum = parent_risk;
    for (k, &(a, b, want)) in guard.pairs.iter().enumerate() {
        let pa = pre[a * width + row];
        let pb = pre[b * width + row];
        let oa = sign(pa);
        let ob = sign(pb);
        let na = sign(pa + delta * i32::from(xi[a][col]));
        let nb = sign(pb + delta * i32::from(xi[b][col]));
        if na == oa && nb == ob {
            continue;
        }
        let ndot = guard.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        let nna = guard.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        let nnb = guard.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
        if predicted_positive(ndot, nna, nnb, guard.threshold_sq) != want {
            regressed += 1;
        }
        let old_risk = pair_risk(guard.dots[k], guard.na2[k], guard.nb2[k], want, threshold);
        risk_sum += pair_risk(ndot, nna, nnb, want, threshold) - old_risk;
    }
    (regressed, risk_sum)
}

pub(crate) const fn soft_enabled(penalty: f64, margin_penalty: f64) -> bool {
    penalty > 0.0 || margin_penalty > 0.0
}

pub(crate) fn selection_cost(
    fit_cost: f64,
    regressions: usize,
    risk: f64,
    penalty: f64,
    margin_penalty: f64,
) -> f64 {
    fit_cost + penalty * regressions as f64 + margin_penalty * risk
}

#[cfg(test)]
mod tests {
    use super::{risk_sum, soft_terms_after};
    use crate::guard::GuardSet;

    #[test]
    fn soft_terms_track_guard_regressions_and_risk() {
        let pairs = vec![(0, 1, true), (2, 3, false)];
        let pre = vec![1, 1, 1, 1, 1, 1, -1, 1];
        let xi = vec![vec![1, 0], vec![1, 0], vec![1, 0], vec![1, 0]];
        let guard = GuardSet::new(pairs, &pre, 2, 0.25);
        assert_eq!(guard.regressions(), 0);
        let before = risk_sum(&guard);
        let (soft, risk) = soft_terms_after(&guard, before, &pre, &xi, 2, 0, 0, 2);
        assert_eq!(soft, 1);
        assert!(risk > before);
        let new_pre = vec![3, 1, 3, 1, 3, 1, 1, 1];
        let after = guard.after_edit(&pre, &new_pre, 2, 0);
        assert_eq!(after.regressions(), soft);
        assert!((risk_sum(&after) - risk).abs() < 1e-12);
        assert!(!guard.allows(&pre, &xi, 2, 0, 0, 2));
    }
}
