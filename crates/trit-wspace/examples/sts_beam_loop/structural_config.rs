//! 结构编辑参数聚合与报告配置视图。

use super::{block_args, lowrank_args};
use crate::cli::Args;
use serde_json::{Value, json};
pub(crate) struct StructuralArgs {
    pub(crate) lowrank: lowrank_args::LowRankArgs,
    pub(crate) block: block_args::BlockArgs,
    pub(crate) positive_weight: f64,
    pub(crate) residual_edit_budget: f64,
}
impl Default for StructuralArgs {
    fn default() -> Self {
        Self {
            lowrank: lowrank_args::LowRankArgs::default(),
            block: block_args::BlockArgs::default(),
            positive_weight: 1.0,
            residual_edit_budget: 0.0,
        }
    }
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
        "positive_weight": args.gen_opts.structural.positive_weight,
        "residual_edit_budget": args.gen_opts.structural.residual_edit_budget,
    });
    if let Some(folds) = cv_folds {
        value["cv_folds"] = json!(folds);
    }
    value
}
