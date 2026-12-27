//! `sts_beam_loop` 结构编辑（低秩 / 块对角低秩）的单切分运行与报告。
use crate::cli::Args;
use crate::data::{self, Loaded};
use crate::search::{Ctx, initial_state};
use crate::{external, report, significance};
use serde_json::{Value, json};
use std::time::Instant;
use trit_wspace::certify::Certificate;
#[path = "block.rs"]
mod block;
#[path = "lowrank.rs"]
mod lowrank;
#[path = "threshold_sweep.rs"]
mod threshold_sweep;

pub(crate) fn run(
    args: &Args,
    data: &Loaded,
    train: &[usize],
    test: &[usize],
    started: Instant,
) -> Value {
    let guard_pairs = data::guard_pairs(data, &args.guard_keep, train, &[]);
    let guard_len = guard_pairs.len();
    let ctx = Ctx::new(
        data.xi.clone(),
        data.pairs.clone(),
        data.want.clone(),
        train,
        data.rows,
        data.cols,
        args.threshold,
        &args.objective,
        args.gen_opts.margin_buffer,
        &data.base_net,
        guard_pairs,
        args.guard_penalty,
        args.guard_margin_penalty,
        args.guard_terminal_zero,
        &args.edit_space,
        args.pair_pool,
    );
    let base_state = initial_state(data.base_net.clone(), &ctx);
    crate::baseline_check::check_initial(data, &base_state, train);
    let is_block = args.edit_space == "block";
    let (net, summary) = if is_block {
        block::train(&data.base_net, args, &ctx)
    } else {
        lowrank::train(&data.base_net, args, &ctx)
    };
    let state = initial_state(net, &ctx);
    let final_pred = data::judge(&state.net, &data.pairs, &data.sentences, args.threshold);
    let all: Vec<usize> = (0..data.base_count).collect();
    let external = external::audit(args, data, &state.net);
    let base_pred = &data.base_pred;
    let (keep, edit_report) = data::reports(&data.want, base_pred, &final_pred);
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: data.base_net.state_hash(),
        edited_state: state.net.state_hash(),
    };
    let mut out = json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "objective": args.objective,
        "config": report::config(args, None),
        "shared_policy_training_ms": 0.0,
        "policy": {"weights": [], "bias": []},
        "split": {"train": train.len(), "test": test.len(), "train_ratio": args.train_ratio},
        "baseline": {
            "all": data::metrics(base_pred, &data.want, &all),
            "train": data::metrics(base_pred, &data.want, train),
            "test": data::metrics(base_pred, &data.want, test),
        },
        "final": {
            "all": data::metrics(&final_pred, &data.want, &all),
            "train": data::metrics(&final_pred, &data.want, train),
            "test": data::metrics(&final_pred, &data.want, test),
        },
        "edit": edit_report.to_json(),
        "search": {
            "baseline_fast_cost": base_state.cost,
            "final_fast_cost": state.cost,
            "baseline_fast_wrong": base_state.wrong,
            "final_fast_wrong": state.wrong,
            "guard_pairs": guard_len,
            "baseline_guard_regressions": base_state.guard_regressions,
            "final_guard_regressions": state.guard_regressions,
            "final_guard_margin_risk": state.guard_risk,
            "guard_rejects": 0,
            "oracle_evals": 0,
        },
        "rounds": [],
        "steps_taken": 0,
        "steps": [],
        "significance": significance::report(base_pred, &final_pred, data, train, test, args.seed),
        "external": external,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    if is_block {
        out["block"] = summary;
    } else {
        out["lowrank"] = summary;
    }
    threshold_sweep::attach(&mut out, args, data, &state.net, train, test);
    out
}
