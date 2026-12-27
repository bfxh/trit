//! 结构编辑参数聚合、解析、校验与报告配置视图。

use crate::cli::Args;
use serde_json::{Value, json};

#[path = "block_args.rs"]
pub(crate) mod block_args;
#[path = "lowrank_args.rs"]
pub(crate) mod lowrank_args;

#[derive(Default)]
pub(crate) struct StructuralArgs {
    pub(crate) lowrank: lowrank_args::LowRankArgs,
    pub(crate) block: block_args::BlockArgs,
}

pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    lowrank_args::try_parse(args, arg, it) || block_args::try_parse(args, arg, it)
}

pub(crate) fn validate(args: &Args) {
    lowrank_args::validate(args);
    block_args::validate(args);
}

pub(crate) fn config(args: &Args, cv_folds: Option<usize>) -> Value {
    let mut value = json!({
        "rounds": args.rounds,
        "beam_width": args.beam_width,
        "horizon": args.horizon,
        "expand": args.expand,
        "ranker": args.ranker,
        "guard_keep": args.guard_keep, "guard_penalty": args.guard_penalty, "guard_margin_penalty": args.guard_margin_penalty,
        "guard_terminal_zero": args.guard_terminal_zero,
        "edit_space": args.edit_space, "pair_pool": args.pair_pool,
        "train_ratio": args.train_ratio,
        "episodes": args.episodes,
        "policy_seed": args.policy_seed,
        "margin_buffer": args.gen_opts.margin_buffer,
        "extra_train_pairs": args.gen_opts.extra_train_pairs,
        "all_test": args.gen_opts.all_test,
        "lowrank": lowrank_args::config(args),
        "block": block_args::config(args),
    });
    if let Some(folds) = cv_folds {
        value["cv_folds"] = json!(folds);
    }
    value
}
