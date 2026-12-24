//! E3 冲突实验的聚合统计与 t 区间。

#[derive(Clone, Copy)]
pub(super) struct PairRec {
    pub jaccard: f64,
    pub conflicts: usize,
    pub cosine: f64,
    pub sat: f64,
    pub acc: f64,
    pub random_acc: f64,
    pub matched_acc: f64,
}

#[derive(Default, Clone, Copy)]
pub(super) struct Agg {
    pub count: usize,
    pub jaccard: f64,
    pub conflicts: f64,
    pub cosine: f64,
    pub sat: f64,
    pub acc: f64,
    pub random_acc: f64,
    pub matched_acc: f64,
    pub conflict_pairs: usize,
}

impl Agg {
    pub(super) fn push(&mut self, rec: PairRec) {
        self.count += 1;
        self.jaccard += rec.jaccard;
        self.conflicts += rec.conflicts as f64;
        self.cosine += rec.cosine;
        self.sat += rec.sat;
        self.acc += rec.acc;
        self.random_acc += rec.random_acc;
        self.matched_acc += rec.matched_acc;
        if rec.conflicts > 0 {
            self.conflict_pairs += 1;
        }
    }

    pub(super) fn mean(self) -> Self {
        let n = self.count.max(1) as f64;
        Self {
            count: self.count,
            jaccard: self.jaccard / n,
            conflicts: self.conflicts / n,
            cosine: self.cosine / n,
            sat: self.sat / n,
            acc: self.acc / n,
            random_acc: self.random_acc / n,
            matched_acc: self.matched_acc / n,
            conflict_pairs: self.conflict_pairs,
        }
    }
}

pub(super) fn mean(values: &[f64]) -> f64 {
    values.iter().sum::<f64>() / values.len().max(1) as f64
}

pub(super) fn ci95(seed_means: &[f64]) -> (f64, f64, f64) {
    let n = seed_means.len() as f64;
    let mean = seed_means.iter().sum::<f64>() / n;
    let var = seed_means.iter().map(|v| (v - mean).powi(2)).sum::<f64>() / (n - 1.0).max(1.0);
    let se = (var / n).sqrt();
    let t = match seed_means.len() {
        0..=2 => 12.706,
        3 => 2.306,
        4 => 2.132,
        5 => 2.571,
        6 => 2.447,
        7 => 2.365,
        8 => 2.306,
        _ => 1.96,
    };
    (mean, mean - t * se, mean + t * se)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ci95_brackets_mean() {
        let (mean, lo, hi) = ci95(&[0.1, 0.2, 0.3, 0.4]);
        assert!((mean - 0.25).abs() < 1e-12);
        assert!(lo < mean && mean < hi);
    }
}
