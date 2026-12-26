//! STS 目标函数：legacy `margin`、对称 `margin_sym` 与 `misclass` 的逐对代价。

use super::Ctx;
use crate::math::predicted_positive;

impl Ctx {
    pub(crate) fn pair_cost(&self, k: usize, ndot: i64, nna: i64, nnb: i64) -> f64 {
        let denom = ((nna as f64) * (nnb as f64)).sqrt();
        let cos = if denom > 0.0 {
            ndot as f64 / denom
        } else {
            0.0
        };
        if !self.legacy_margin {
            let margin = if self.train_want[k] {
                cos - self.threshold
            } else {
                self.threshold - cos
            };
            return (self.margin_buffer - margin).max(0.0);
        }
        let signed = if self.train_want[k] { cos } else { -cos };
        (self.margin_target - signed).max(0.0)
    }

    pub(crate) fn count_wrong(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> usize {
        let mut wrong = 0usize;
        for k in 0..dots.len() {
            if predicted_positive(dots[k], na2[k], nb2[k], self.threshold_sq) != self.train_want[k]
            {
                wrong += 1;
            }
        }
        wrong
    }
}
