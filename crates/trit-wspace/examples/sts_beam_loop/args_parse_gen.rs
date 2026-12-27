//! 泛化专项 CLI 解析。
#[path = "structural_args.rs"]
pub(crate) mod structural_args;
use crate::cli::Args;
pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    if structural_args::try_parse(args, arg, it) {
        return true;
    }
    match arg {
        "--margin-buffer" => args.gen_opts.margin_buffer = it.next().unwrap().parse().unwrap(),
        "--extra-train-pairs" => {
            args.gen_opts.extra_train_pairs = Some(it.next().expect("extra-train-pairs"))
        }
        "--all-test" => args.gen_opts.all_test = true,
        "--guard-terminal-zero" => args.guard_terminal_zero = true,
        "--guard-margin-penalty" => {
            args.guard_margin_penalty = it
                .next()
                .expect("guard-margin-penalty")
                .parse()
                .expect("guard-margin-penalty");
        }
        _ => return false,
    }
    true
}
