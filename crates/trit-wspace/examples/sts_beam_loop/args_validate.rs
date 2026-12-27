//! `sts_beam_loop` 的参数校验。
#[path = "args_validate_gen.rs"]
mod args_validate_gen;
use crate::cli::Args;

const MAX_EXPAND: usize = 4096;
pub(crate) fn validate(args: &Args) {
    args_validate_gen::validate(args);
    assert!(!args.pairs.is_empty() && !args.safetensors.is_empty());
    assert!((2..=9).contains(&args.train_ratio));
    assert!(args.threshold > 0.0 && args.threshold <= 1.0);
    assert!((1..=64).contains(&args.rounds));
    assert!((1..=64).contains(&args.beam_width));
    assert!((1..=32).contains(&args.horizon));
    assert!(
        args.expand == 0 || (1..=MAX_EXPAND).contains(&args.expand),
        "--expand 只支持 0（全候选）或 1..={MAX_EXPAND}"
    );
    assert!((1..=100_000).contains(&args.episodes));
    assert!(matches!(
        args.objective.as_str(),
        "margin" | "margin_sym" | "misclass"
    ));
    assert!(
        args.ranker == "policy" || args.ranker == "random",
        "--ranker 只支持 policy / random"
    );
    assert!(
        ["off", "train", "all", "val"].contains(&args.guard_keep.as_str()),
        "--guard-keep 只支持 off / train / all / val"
    );
    assert!(
        args.cv_folds == 0 || (2..=10).contains(&args.cv_folds),
        "--cv-folds 只支持 0（关闭）或 2..=10"
    );
    crate::args_validate_baseline::validate_baseline(args);
}
