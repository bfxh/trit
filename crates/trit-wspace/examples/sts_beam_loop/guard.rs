//! 保持集硬约束：对 baseline 判对的 guard pairs 维护增量点积与范数统计。

use crate::math::{predicted_positive, sign};

#[derive(Clone)]
pub(crate) struct GuardSet {
    pub(crate) pairs: Vec<(usize, usize, bool)>,
    pub(crate) dots: Vec<i64>,
    pub(crate) na2: Vec<i64>,
    pub(crate) nb2: Vec<i64>,
    regressions: usize,
    pub(crate) threshold_sq: f64,
}

impl GuardSet {
    pub(crate) fn new(
        pairs: Vec<(usize, usize, bool)>,
        pre: &[i32],
        width: usize,
        threshold_sq: f64,
    ) -> Self {
        let mut dots = vec![0i64; pairs.len()];
        let mut na2 = vec![0i64; pairs.len()];
        let mut nb2 = vec![0i64; pairs.len()];
        for (k, &(a, b, _)) in pairs.iter().enumerate() {
            let (mut d, mut na, mut nb) = (0i64, 0i64, 0i64);
            for row in 0..width {
                let x = i64::from(sign(pre[a * width + row]));
                let y = i64::from(sign(pre[b * width + row]));
                d += x * y;
                na += x * x;
                nb += y * y;
            }
            dots[k] = d;
            na2[k] = na;
            nb2[k] = nb;
        }
        let mut out = Self {
            pairs,
            dots,
            na2,
            nb2,
            regressions: 0,
            threshold_sq,
        };
        out.regressions = out.count_regressions();
        out
    }

    pub(crate) const fn regressions(&self) -> usize {
        self.regressions
    }

    fn count_regressions(&self) -> usize {
        let mut regressed = 0usize;
        for (k, &(_, _, want)) in self.pairs.iter().enumerate() {
            if predicted_positive(self.dots[k], self.na2[k], self.nb2[k], self.threshold_sq) != want
            {
                regressed += 1;
            }
        }
        regressed
    }

    pub(crate) fn allows(
        &self,
        pre: &[i32],
        xi: &[Vec<i8>],
        width: usize,
        row: usize,
        col: usize,
        delta: i32,
    ) -> bool {
        for (k, &(a, b, want)) in self.pairs.iter().enumerate() {
            let pa = pre[a * width + row];
            let pb = pre[b * width + row];
            let oa = sign(pa);
            let ob = sign(pb);
            let na = sign(pa + delta * i32::from(xi[a][col]));
            let nb = sign(pb + delta * i32::from(xi[b][col]));
            let ndot = self.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
            let nna = self.na2[k] - i64::from(oa * oa) + i64::from(na * na);
            let nnb = self.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
            if predicted_positive(ndot, nna, nnb, self.threshold_sq) != want {
                return false;
            }
        }
        true
    }

    pub(crate) fn after_edit(
        &self,
        parent_pre: &[i32],
        pre: &[i32],
        width: usize,
        row: usize,
    ) -> Self {
        let mut out = self.clone();
        for (k, &(a, b, _)) in self.pairs.iter().enumerate() {
            let oa = sign(parent_pre[a * width + row]);
            let ob = sign(parent_pre[b * width + row]);
            let na = sign(pre[a * width + row]);
            let nb = sign(pre[b * width + row]);
            out.dots[k] = self.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
            out.na2[k] = self.na2[k] - i64::from(oa * oa) + i64::from(na * na);
            out.nb2[k] = self.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
        }
        out.regressions = out.count_regressions();
        out
    }
}
