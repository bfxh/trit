//! 外层 train 内的 K 折交叉验证。
//!
//! 每折取 train 的 K-1 折做搜索目标（fit），留 1 折做 validation；`--guard-keep val`
//! 只保护当前折 baseline 判对的 validation pairs（无 test 标签泄漏），外层 test 仅作
//! 最终审计。报告同时给出各折明细、OOF validation 汇总与 test 汇总。

use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::certify::Certificate;
use trit_wspace::learned::rl::RlPolicy;

use crate::cli::Args;
use crate::data::{self, Loaded};
use crate::policy::{Ranker, Rng};
use crate::run::run_search;

fn partition(train: &[usize], k: usize) -> Vec<(Vec<usize>, Vec<usize>)> {
    (0..k)
        .map(|fold| {
            let mut fit = Vec::new();
            let mut val = Vec::new();
            for (pos, &index) in train.iter().enumerate() {
                if pos % k == fold {
                    val.push(index);
                } else {
                    fit.push(index);
                }
            }
            (fit, val)
        })
        .collect()
}

fn wrong_delta(after: &Value, before: &Value) -> i64 {
    after["wrong"].as_u64().unwrap_or(0) as i64 - before["wrong"].as_u64().unwrap_or(0) as i64
}

fn summary(
    pairs: usize,
    baseline_wrong: usize,
    wrongs: &[usize],
    regressions: &[usize],
    certified_folds: usize,
) -> Value {
    let mean = if wrongs.is_empty() {
        0.0
    } else {
        wrongs.iter().sum::<usize>() as f64 / wrongs.len() as f64
    };
    let min = wrongs.iter().copied().min().unwrap_or(0);
    let max = wrongs.iter().copied().max().unwrap_or(0);
    json!({
        "pairs": pairs,
        "baseline_wrong": baseline_wrong,
        "fold_final_wrong": wrongs,
        "mean_final_wrong": mean,
        "min_final_wrong": min,
        "max_final_wrong": max,
        "mean_delta_wrong": mean - baseline_wrong as f64,
        "improved_folds": wrongs.iter().filter(|&&wrong| wrong < baseline_wrong).count(),
        "flat_folds": wrongs.iter().filter(|&&wrong| wrong == baseline_wrong).count(),
        "regressed_folds": wrongs.iter().filter(|&&wrong| wrong > baseline_wrong).count(),
        "keep_regressions_by_fold": regressions,
        "keep_regressions_total": regressions.iter().sum::<usize>(),
        "certified_folds": certified_folds,
    })
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn run(
    data: &Loaded,
    args: &Args,
    policy: &RlPolicy,
    policy_ms: f64,
    train: &[usize],
    test: &[usize],
    started: Instant,
) -> Value {
    let k = args.cv_folds;
    let all: Vec<usize> = (0..data.pairs.len()).collect();
    let base_pred = &data.base_pred;
    let baseline_all = data::metrics(base_pred, &data.want, &all);
    let baseline_train = data::metrics(base_pred, &data.want, train);
    let baseline_test = data::metrics(base_pred, &data.want, test);
    let baseline_all_wrong = baseline_all["wrong"].as_u64().unwrap_or(0) as usize;
    let baseline_train_wrong = baseline_train["wrong"].as_u64().unwrap_or(0) as usize;
    let baseline_test_wrong = baseline_test["wrong"].as_u64().unwrap_or(0) as usize;
    let ranker = if args.ranker == "random" {
        Ranker::Random
    } else {
        Ranker::Policy
    };
    let partitions = partition(train, k);
    let mut fold_reports = Vec::with_capacity(k);
    let mut fold_fit_sizes = Vec::with_capacity(k);
    let mut fold_val_sizes = Vec::with_capacity(k);
    let mut oof_final_wrong = 0usize;
    let mut oof_keep_regressions = 0usize;
    let mut guard_pairs_total = 0usize;
    let mut test_wrongs = Vec::with_capacity(k);
    let mut test_regressions = Vec::with_capacity(k);
    let mut all_wrongs = Vec::with_capacity(k);
    let mut all_regressions = Vec::with_capacity(k);
    let mut certified_folds = 0usize;
    for (fold, (fit, val)) in partitions.iter().enumerate() {
        let fold_started = Instant::now();
        let guard_pairs = data::guard_pairs(data, &args.guard_keep, train, val);
        let guard_len = guard_pairs.len();
        guard_pairs_total += guard_len;
        let fold_seed =
            args.seed ^ 0x5eed_5eed ^ ((fold as u64 + 1).wrapping_mul(0x9E37_79B9_7F4A_7C15));
        let mut rng = Rng::new(fold_seed);
        let outcome = run_search(
            data,
            args,
            policy,
            ranker,
            &mut rng,
            fit,
            guard_pairs,
            &[("fit", fit), ("val", val), ("test", test), ("all", &all)],
        );
        let final_pred = &outcome.final_pred;
        let fit_before = data::metrics(base_pred, &data.want, fit);
        let fit_after = data::metrics(final_pred, &data.want, fit);
        let val_before = data::metrics(base_pred, &data.want, val);
        let val_after = data::metrics(final_pred, &data.want, val);
        let test_after = data::metrics(final_pred, &data.want, test);
        let all_after = data::metrics(final_pred, &data.want, &all);
        let fit_reg = data::keep_regressions(base_pred, final_pred, &data.want, fit);
        let val_reg = data::keep_regressions(base_pred, final_pred, &data.want, val);
        let test_reg = data::keep_regressions(base_pred, final_pred, &data.want, test);
        let all_reg = data::keep_regressions(base_pred, final_pred, &data.want, &all);
        let edited_state = outcome.state.net.state_hash();
        let certificate = Certificate {
            keep: data::reports(&data.want, base_pred, final_pred).0,
            edit: None,
            patch: None,
            allow: 0,
            base_state: data.base_net.state_hash(),
            edited_state,
        };
        let certified = certificate.passed();
        if certified {
            certified_folds += 1;
        }
        let oof_wrong = val_after["wrong"].as_u64().unwrap_or(0) as usize;
        let test_wrong = test_after["wrong"].as_u64().unwrap_or(0) as usize;
        let all_wrong = all_after["wrong"].as_u64().unwrap_or(0) as usize;
        oof_final_wrong += oof_wrong;
        oof_keep_regressions += val_reg;
        test_wrongs.push(test_wrong);
        test_regressions.push(test_reg);
        all_wrongs.push(all_wrong);
        all_regressions.push(all_reg);
        fold_fit_sizes.push(fit.len());
        fold_val_sizes.push(val.len());
        let steps_taken = outcome.state.steps.len();
        let steps_json = data::steps_json(&outcome.state.steps);
        let final_fast_cost = outcome.state.cost;
        let final_fast_wrong = outcome.state.wrong;
        let final_guard_regressions = outcome.state.guard_regressions;
        fold_reports.push(json!({
            "fold": fold,
            "fit_pairs": fit.len(),
            "val_pairs": val.len(),
            "baseline": {
                "fit": fit_before,
                "val": val_before,
                "test": baseline_test.clone(),
                "all": baseline_all.clone(),
            },
            "final": {
                "fit": fit_after,
                "val": val_after,
                "test": test_after,
                "all": all_after,
            },
            "fit_wrong_delta": wrong_delta(&fit_after, &fit_before),
            "val_wrong_delta": wrong_delta(&val_after, &val_before),
            "test_wrong_delta": wrong_delta(&test_after, &baseline_test),
            "all_wrong_delta": wrong_delta(&all_after, &baseline_all),
            "keep_regressions": {
                "fit": fit_reg,
                "val": val_reg,
                "test": test_reg,
                "all": all_reg,
            },
            "guard_pairs": guard_len,
            "guard_rejects": outcome.guard_rejects,
            "guard_regressions": final_guard_regressions,
            "oracle_evals": outcome.oracle_evals,
            "search": {
                "baseline_fast_cost": outcome.base_cost,
                "final_fast_cost": final_fast_cost,
                "baseline_fast_wrong": outcome.base_wrong,
                "final_fast_wrong": final_fast_wrong,
                "baseline_guard_regressions": outcome.base_guard_regressions,
                "final_guard_regressions": final_guard_regressions,
            },
            "certificate": {
                "certified": certified,
                "keep_pairs": certificate.keep.samples,
                "keep_before_loss": certificate.keep.before_loss,
                "keep_after_loss": certificate.keep.after_loss,
                "keep_fixed": certificate.keep.fixed,
                "keep_regressed": certificate.keep.regressed,
            },
            "rounds": outcome.rounds,
            "steps_taken": steps_taken,
            "steps": steps_json,
            "elapsed_ms": fold_started.elapsed().as_secs_f64() * 1000.0,
        }));
    }
    let oof_final = json!({
        "pairs": train.len(),
        "right": train.len() - oof_final_wrong,
        "wrong": oof_final_wrong,
    });
    let oof_delta = oof_final_wrong as i64 - baseline_train_wrong as i64;
    let test_summary = summary(
        test.len(),
        baseline_test_wrong,
        &test_wrongs,
        &test_regressions,
        certified_folds,
    );
    let all_summary = summary(
        all.len(),
        baseline_all_wrong,
        &all_wrongs,
        &all_regressions,
        certified_folds,
    );
    json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "objective": args.objective,
        "config": {
            "rounds": args.rounds,
            "beam_width": args.beam_width,
            "horizon": args.horizon,
            "expand": args.expand,
            "ranker": args.ranker,
            "guard_keep": args.guard_keep,
            "train_ratio": args.train_ratio,
            "cv_folds": k,
            "episodes": args.episodes,
            "policy_seed": args.policy_seed,
        },
        "shared_policy_training_ms": policy_ms,
        "policy": {
            "weights": &policy.weights,
            "bias": policy.bias,
        },
        "split": {
            "train": train.len(),
            "test": test.len(),
            "train_ratio": args.train_ratio,
            "cv_folds": k,
            "fold_fit_sizes": fold_fit_sizes,
            "fold_val_sizes": fold_val_sizes,
        },
        "baseline": {
            "all": baseline_all,
            "train": baseline_train,
            "test": baseline_test,
        },
        "cv": {
            "folds": k,
            "guard_keep": args.guard_keep,
            "oof_val": {
                "pairs": train.len(),
                "baseline": data::metrics(base_pred, &data.want, train),
                "final": oof_final,
                "delta_wrong": oof_delta,
                "keep_regressions": oof_keep_regressions,
                "guard_pairs_total": guard_pairs_total,
            },
            "test_summary": test_summary,
            "all_summary": all_summary,
            "fold_reports": fold_reports,
        },
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    })
}

#[cfg(test)]
mod tests {
    use super::partition;

    #[test]
    fn partition_covers_train_disjointly() {
        let train: Vec<usize> = (0..11).collect();
        let folds = partition(&train, 5);
        assert_eq!(folds.len(), 5);
        let mut seen = vec![false; train.len()];
        for (fit, val) in &folds {
            assert_eq!(fit.len() + val.len(), train.len());
            for &index in val {
                assert!(!seen[index]);
                seen[index] = true;
            }
            assert!(fit.iter().all(|index| !val.contains(index)));
        }
        assert!(seen.into_iter().all(|hit| hit));
        assert_eq!(
            folds.iter().map(|(_, val)| val.len()).collect::<Vec<_>>(),
            vec![3, 2, 2, 2, 2]
        );
    }
}
