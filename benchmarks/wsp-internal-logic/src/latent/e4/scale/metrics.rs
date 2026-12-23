//! E4 规模 sweep 的评分、汇总与模型级 95% t 置信区间。

use super::super::cond_mutual_info;
use super::{CONDITIONS, Z_COUNT, code_of, is_uniform, target_code};

#[derive(Default, Clone, Copy)]
pub(super) struct Metrics {
    pub(super) train: Tally,
    pub(super) held: Tally,
    pub(super) nondeg: Tally,
}

#[derive(Default, Clone, Copy)]
pub(super) struct Tally {
    pub(super) exact: usize,
    pub(super) total: usize,
    pub(super) swap: usize,
    pub(super) swap_total: usize,
    pub(super) cmi: f64,
}

fn tally(outputs: &[Vec<usize>], conditions: &[usize]) -> Tally {
    let mut out = Tally {
        total: conditions.len() * Z_COUNT,
        swap_total: conditions.len() * Z_COUNT * (Z_COUNT - 1) / 2,
        ..Tally::default()
    };
    let rows: Vec<Vec<usize>> = conditions.iter().map(|&c| outputs[c].clone()).collect();
    out.cmi = cond_mutual_info(&rows);
    for &c in conditions {
        for z in 0..Z_COUNT {
            if outputs[c][z] == target_code(c, z) {
                out.exact += 1;
            }
        }
        for a in 0..Z_COUNT {
            for b in (a + 1)..Z_COUNT {
                if outputs[c][a] != outputs[c][b] {
                    out.swap += 1;
                }
            }
        }
    }
    out
}

pub(super) fn score<F: Fn(usize, usize) -> Vec<f32>>(logits: F, held: &[usize; 4]) -> Metrics {
    let outputs: Vec<Vec<usize>> = (0..CONDITIONS)
        .map(|c| (0..Z_COUNT).map(|z| code_of(&logits(c, z))).collect())
        .collect();
    let train_conditions: Vec<usize> = (0..CONDITIONS).filter(|c| !held.contains(c)).collect();
    let nondeg: Vec<usize> = held.iter().copied().filter(|&c| !is_uniform(c)).collect();
    Metrics {
        train: tally(&outputs, &train_conditions),
        held: tally(&outputs, held),
        nondeg: tally(&outputs, &nondeg),
    }
}

fn pct(t: &Tally, exact: bool) -> f64 {
    if exact {
        if t.total > 0 {
            t.exact as f64 / t.total as f64
        } else {
            0.0
        }
    } else if t.swap_total > 0 {
        t.swap as f64 / t.swap_total as f64
    } else {
        0.0
    }
}

#[derive(Default)]
pub(super) struct Acc {
    rows: Vec<[f64; 7]>,
}

impl Acc {
    pub(super) fn add(&mut self, m: &Metrics) {
        self.rows.push([
            pct(&m.train, true),
            pct(&m.held, true),
            pct(&m.held, false),
            m.held.cmi,
            pct(&m.nondeg, true),
            pct(&m.nondeg, false),
            m.nondeg.cmi,
        ]);
    }

    fn mean(&self, col: usize) -> f64 {
        self.rows.iter().map(|row| row[col]).sum::<f64>() / self.rows.len() as f64
    }

    fn ci95(&self, col: usize) -> (f64, f64) {
        let mean = self.mean(col);
        let n = self.rows.len();
        if n < 2 {
            return (mean, mean);
        }
        let var = self
            .rows
            .iter()
            .map(|row| (row[col] - mean).powi(2))
            .sum::<f64>()
            / (n as f64 - 1.0);
        // 95% two-sided Student t critical values for df=1..=16.
        const T95: [f64; 16] = [
            12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, 2.201, 2.179,
            2.160, 2.145, 2.131, 2.120,
        ];
        let t = T95[(n - 2).min(T95.len() - 1)];
        let half = t * (var / n as f64).sqrt();
        (mean - half, mean + half)
    }

    pub(super) fn line(&self, label: &str) {
        println!(
            "  {label}: train={:.3} held={:.3} held_swap={:.3} held_I={:.3} | nondeg_held={:.3} nondeg_swap={:.3} nondeg_I={:.3}",
            self.mean(0),
            self.mean(1),
            self.mean(2),
            self.mean(3),
            self.mean(4),
            self.mean(5),
            self.mean(6)
        );
        let (hlo, hhi) = self.ci95(1);
        let (slo, shi) = self.ci95(2);
        let (ilo, ihi) = self.ci95(3);
        let (nlo, nhi) = self.ci95(4);
        let (nslo, nshi) = self.ci95(5);
        let (nilo, nihi) = self.ci95(6);
        println!(
            "    ci95: held=[{hlo:.3},{hhi:.3}] held_swap=[{slo:.3},{shi:.3}] held_I=[{ilo:.3},{ihi:.3}] | nondeg_held=[{nlo:.3},{nhi:.3}] nondeg_swap=[{nslo:.3},{nshi:.3}] nondeg_I=[{nilo:.3},{nihi:.3}]"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn acc_ci95_contains_mean_and_zero_width_for_constant() {
        let mut acc = Acc::default();
        let metric = Metrics {
            train: Tally {
                exact: 2,
                total: 2,
                swap: 0,
                swap_total: 0,
                cmi: 1.0,
            },
            held: Tally {
                exact: 1,
                total: 2,
                swap: 1,
                swap_total: 2,
                cmi: 0.5,
            },
            nondeg: Tally {
                exact: 1,
                total: 2,
                swap: 1,
                swap_total: 2,
                cmi: 0.5,
            },
        };
        for _ in 0..4 {
            acc.add(&metric);
        }
        for col in 0..7 {
            let mean = acc.mean(col);
            let (lo, hi) = acc.ci95(col);
            assert!((lo - mean).abs() < 1e-12);
            assert!((hi - mean).abs() < 1e-12);
        }
    }
}
