//! 结构编辑参数聚合、解析与校验。
use crate::cli::Args;
#[path = "block_args.rs"]
pub(crate) mod block_args;
#[path = "lowrank_args.rs"]
pub(crate) mod lowrank_args;
#[path = "structural_config.rs"]
mod structural_config;
#[path = "structural_control_args.rs"]
mod structural_control_args;
pub(crate) use structural_config::{StructuralArgs, config};
pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    if structural_control_args::try_parse(args, arg, it) {
        return true;
    }
    lowrank_args::try_parse(args, arg, it) || block_args::try_parse(args, arg, it)
}
pub(crate) fn validate(args: &Args) {
    structural_control_args::validate(args);
    lowrank_args::validate(args);
    block_args::validate(args);
}
