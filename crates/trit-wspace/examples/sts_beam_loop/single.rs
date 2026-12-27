//! `sts_beam_loop` 单切分（非 CV）的运行与报告。
use crate::cli::Args;
use crate::data::{self, Loaded};
use crate::policy::{Ranker, Rng};
use crate::{external, report, run, significance};
use serde_json::{Value, json};
use std::time::Instant;
use trit_wspace::certify::Certificate;
use trit_wspace::learned::rl::RlPolicy;
mod lowrank_report;
#[allow(clippy::too_many_arguments)]
pub(crate) fn run(
    args: &Args,
    policy: &RlPolicy,
    policy_ms: f64,
    data: &Loaded,
    train: &[usize],
    test: &[usize],
    started: Instant,
) -> Value {
    if matches!(args.edit_space.as_str(), "lowrank" | "block") {
        return lowrank_report::run(args, data, train, test, started);
    }
    let ranker = if args.ranker == "random" {
        Ranker::Random
    } else {
        Ranker::Policy
    };
    let guard_pairs = data::guard_pairs(data, &args.guard_keep, train, &[]);
    let mut rng = Rng::new(args.seed ^ 0x5eed_5eed);
    let run = run::run_search(
        data,
        args,
        policy,
        ranker,
        &mut rng,
        train,
        guard_pairs.clone(),
        &[("train", train), ("test", test)],
    );
    let all: Vec<usize> = (0..data.base_count).collect();
    let external = external::audit(args, data, &run.state.net);
    let base_pred = &data.base_pred;
    let final_pred = &run.final_pred;
    let (keep, edit_report) = data::reports(&data.want, base_pred, final_pred);
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: data.base_net.state_hash(),
        edited_state: run.state.net.state_hash(),
    };
    let steps_json = data::steps_json(&run.state.steps);
    json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "objective": args.objective,
        "config": report::config(args, None),
        "shared_policy_training_ms": policy_ms,
        "policy": {
            "weights": policy.weights,
            "bias": policy.bias,
        },
        "split": {"train": train.len(), "test": test.len(), "train_ratio": args.train_ratio},
        "baseline": {
            "all": data::metrics(base_pred, &data.want, &all),
            "train": data::metrics(base_pred, &data.want, train),
            "test": data::metrics(base_pred, &data.want, test),
        },
        "final": {
            "all": data::metrics(final_pred, &data.want, &all),
            "train": data::metrics(final_pred, &data.want, train),
            "test": data::metrics(final_pred, &data.want, test),
        },
        "edit": edit_report.to_json(),
        "search": {
            "baseline_fast_cost": run.base_cost,
            "final_fast_cost": run.state.cost,
            "baseline_fast_wrong": run.base_wrong,
            "final_fast_wrong": run.state.wrong,
            "guard_pairs": guard_pairs.len(),
            "baseline_guard_regressions": run.base_guard_regressions,
            "final_guard_regressions": run.state.guard_regressions,
            "final_guard_margin_risk": run.state.guard_risk,
            "guard_rejects": run.guard_rejects,
            "oracle_evals": run.oracle_evals,
        },
        "rounds": run.rounds,
        "steps_taken": run.state.steps.len(),
        "steps": steps_json,
        "significance": significance::report(base_pred, final_pred, data, train, test, args.seed),
        "external": external,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    })
}
