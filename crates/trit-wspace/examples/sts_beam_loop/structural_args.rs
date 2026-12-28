//! 结构编辑参数聚合、解析与校验。

use crate::cli::Args;

#[path = "block_args.rs"]
pub(crate) mod block_args;
#[path = "lowrank_args.rs"]
pub(crate) mod lowrank_args;
#[path = "structural_config.rs"]
mod structural_config;
pub(crate) use structural_config::{StructuralArgs, config};

pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    if arg == "--positive-weight" {
        let raw = it.next().expect("positive-weight 参数值");
        args.gen_opts.structural.positive_weight = raw.parse().expect(arg);
        return true;
    }
    lowrank_args::try_parse(args, arg, it) || block_args::try_parse(args, arg, it)
}

pub(crate) fn validate(args: &Args) {
    let w = args.gen_opts.structural.positive_weight;
    assert!(
        w.is_finite() && (0.1..=20.0).contains(&w),
        "--positive-weight 越界"
    );
    lowrank_args::validate(args);
    block_args::validate(args);
}
