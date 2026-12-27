//! 单次运行的逐对显著性统计：精确 McNemar 检验与配对 bootstrap 置信区间。

use crate::data::Loaded;
use crate::policy::Rng;
use serde_json::{Value, json};

const BOOTSTRAP_ITERS: usize = 10_000;

fn binomial_two_sided(b: usize, c: usize) -> f64 {
    let n = b + c;
    if n == 0 {
        return 1.0;
    }
    let k = b.min(c);
    let mut ln_fact = vec![0.0f64; n + 1];
    for i in 2..=n {
        ln_fact[i] = ln_fact[i - 1] + (i as f64).ln();
    }
    let log_p = |i: usize| -> f64 {
        ln_fact[n] - ln_fact[i] - ln_fact[n - i] - n as f64 * std::f64::consts::LN_2
    };
    let max_log = log_p(k);
    let tail: f64 = (0..=k).map(|i| (log_p(i) - max_log).exp()).sum();
    (2.0 * (max_log + tail.ln()).exp()).min(1.0)
}

fn bootstrap_ci95(deltas: &[i8], seed: u64) -> [f64; 2] {
    if deltas.is_empty() {
        return [0.0, 0.0];
    }
    let mut rng = Rng::new(seed ^ 0xB007_5EED);
    let mut means = Vec::with_capacity(BOOTSTRAP_ITERS);
    for _ in 0..BOOTSTRAP_ITERS {
        let mut sum = 0i64;
        for _ in 0..deltas.len() {
            sum += i64::from(deltas[(rng.next() as usize) % deltas.len()]);
        }
        means.push(sum as f64 / deltas.len() as f64);
    }
    means.sort_by(f64::total_cmp);
    [means[250], means[9_750]]
}

pub(crate) fn summary(
    before: &[bool],
    after: &[bool],
    want: &[bool],
    indices: &[usize],
    seed: u64,
) -> Value {
    let mut fixed = 0usize;
    let mut regressed = 0usize;
    let mut deltas = Vec::with_capacity(indices.len());
    for &index in indices {
        let before_wrong = before[index] != want[index];
        let after_wrong = after[index] != want[index];
        if before_wrong && !after_wrong {
            fixed += 1;
        }
        if !before_wrong && after_wrong {
            regressed += 1;
        }
        deltas.push(i8::from(after_wrong) - i8::from(before_wrong));
    }
    let delta = regressed as i64 - fixed as i64;
    let ci = bootstrap_ci95(&deltas, seed);
    json!({
        "pairs": indices.len(),
        "fixed": fixed,
        "regressed": regressed,
        "wrong_delta": delta,
        "mcnemar_exact_p": binomial_two_sided(fixed, regressed),
        "bootstrap_ci95": ci,
    })
}

pub(crate) fn report(
    before: &[bool],
    after: &[bool],
    data: &Loaded,
    train: &[usize],
    test: &[usize],
    seed: u64,
) -> Value {
    json!({
        "train": summary(before, after, &data.want, train, seed),
        "test": summary(before, after, &data.want, test, seed),
    })
}

#[cfg(test)]
mod tests {
    use super::{binomial_two_sided, summary};

    #[test]
    fn binomial_tail_matches_small_tables() {
        assert_eq!(binomial_two_sided(0, 0), 1.0);
        assert!((binomial_two_sided(1, 1) - 1.0).abs() < 1e-12);
        assert!((binomial_two_sided(0, 10) - 2.0 / 1024.0).abs() < 1e-12);
        assert!(binomial_two_sided(0, 20) < 1e-5);
    }

    #[test]
    fn summary_counts_fixes_regressions_and_ci() {
        let before = [true, false, true, false];
        let after = [true, true, false, false];
        let want = [true, true, true, true];
        let out = summary(&before, &after, &want, &[0, 1, 2, 3], 7);
        assert_eq!(out["fixed"], 1);
        assert_eq!(out["regressed"], 1);
        assert_eq!(out["wrong_delta"], 0);
        assert_eq!(out["mcnemar_exact_p"].as_f64().unwrap(), 1.0);
        let low = out["bootstrap_ci95"][0].as_f64().unwrap();
        let high = out["bootstrap_ci95"][1].as_f64().unwrap();
        assert!(low <= 0.0 && high >= 0.0);
    }
}
