//! `sts_beam_loop` 结构编辑（低秩 / 块对角低秩）的单切分运行与报告。
use crate::cli::Args;
use crate::data::{self, Loaded, multi_layer};
use crate::search::{Ctx, State, initial_state};
use crate::{external, report, significance};
use serde_json::{Value, json};
use std::time::Instant;
use trit_wspace::{Net, certify::Certificate};
#[path = "block.rs"]
mod block;
#[path = "lowrank.rs"]
mod lowrank;
#[path = "structural_quant.rs"]
mod structural_quant;
#[path = "threshold_sweep.rs"]
mod threshold_sweep;
fn train_multi(args: &Args, data: &Loaded, ctx: &Ctx, is_block: bool) -> (Net, Value) {
    let mut net = data.base_net.clone();
    let mut summaries = Vec::new();
    for layer in 0..data.base_net.depth() {
        let xi = if layer == 0 {
            data.xi.clone()
        } else {
            multi_layer::layer_inputs(&net, &data.sentences, layer)
        };
        let (next, summary) = if is_block {
            block::train(&net, args, ctx, layer, &xi)
        } else {
            lowrank::train(&net, args, ctx, layer, &xi)
        };
        net = next;
        summaries.push(summary);
    }
    let summary = json!({
        "phase": "multi_layer_coordinate",
        "passes": 1,
        "order": (0..data.base_net.depth()).collect::<Vec<_>>(),
        "layers": summaries,
    });
    (net, summary)
}
pub(crate) fn run(
    args: &Args,
    data: &Loaded,
    train: &[usize],
    test: &[usize],
    started: Instant,
) -> Value {
    let guard_pairs = data::guard_pairs(data, &args.guard_keep, train, &[]);
    let guard_len = guard_pairs.len();
    let multi_layer_run = data.base_net.depth() > 1;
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
    let base_state: Option<State> = if multi_layer_run {
        None
    } else {
        let state = initial_state(data.base_net.clone(), &ctx);
        crate::baseline_check::check_initial(data, &state, train);
        Some(state)
    };
    let is_block = args.edit_space == "block";
    let (net, summary, multi_summary) = if multi_layer_run {
        let (net, summary) = train_multi(args, data, &ctx, is_block);
        (net, Value::Null, Some(summary))
    } else if is_block {
        let (net, summary) = block::train(&data.base_net, args, &ctx, 0, &data.xi);
        (net, summary, None)
    } else {
        let (net, summary) = lowrank::train(&data.base_net, args, &ctx, 0, &data.xi);
        (net, summary, None)
    };
    let final_state: Option<State> = if multi_layer_run {
        None
    } else {
        Some(initial_state(net.clone(), &ctx))
    };
    let final_net = final_state.as_ref().map_or(&net, |state| &state.net);
    multi_layer::structural_trits::maybe_dump(final_net);
    let final_pred = data::judge(final_net, &data.pairs, &data.sentences, args.threshold);
    let all: Vec<usize> = (0..data.base_count).collect();
    let external = external::audit(args, data, final_net);
    let base_pred = &data.base_pred;
    let (keep, edit_report) = data::reports(&data.want, base_pred, &final_pred);
    let certificate = Certificate {
        keep,
        edit: None,
        patch: None,
        allow: 0,
        base_state: data.base_net.state_hash(),
        edited_state: final_net.state_hash(),
    };
    let search = if let Some(state) = &final_state {
        let base_state = base_state.as_ref().expect("single-layer base state");
        json!({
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
        })
    } else {
        let count_wrong = |pred: &[bool]| {
            train
                .iter()
                .filter(|&&index| pred[index] != data.want[index])
                .count()
        };
        json!({
            "baseline_fast_cost": 0.0,
            "final_fast_cost": 0.0,
            "baseline_fast_wrong": count_wrong(base_pred),
            "final_fast_wrong": count_wrong(&final_pred),
            "guard_pairs": guard_len,
            "baseline_guard_regressions": 0,
            "final_guard_regressions": 0,
            "final_guard_margin_risk": 0.0,
            "guard_rejects": 0,
            "oracle_evals": 0,
            "note": "multi-layer exact judge train wrong; single-layer fast margins omitted",
        })
    };
    let mut out = json!({
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "multi_layer": multi_layer_run,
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
        "search": search,
        "rounds": [],
        "steps_taken": 0,
        "steps": [],
        "significance": significance::report(base_pred, &final_pred, data, train, test, args.seed),
        "external": external,
        "certificate": certificate.to_json(),
        "elapsed_ms": started.elapsed().as_secs_f64() * 1000.0,
    });
    if let Some(summary) = multi_summary {
        out["multi_layer"] = summary;
    } else if is_block {
        out["block"] = summary;
    } else {
        out["lowrank"] = summary;
    }
    threshold_sweep::attach(&mut out, args, data, final_net, train, test);
    out
}
