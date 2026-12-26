//! `sts_beam_loop` 的命令行参数校验。

use crate::cli::Args;

const MAX_EXPAND: usize = 4096;

pub(crate) fn validate(args: &Args) {
    assert!(!args.pairs.is_empty() && !args.safetensors.is_empty());
    assert!((2..=9).contains(&args.train_ratio));
    assert!(args.threshold > 0.0 && args.threshold <= 1.0);
    assert!(args.rounds >= 1 && args.rounds <= 64);
    assert!(args.beam_width >= 1 && args.beam_width <= 64);
    assert!(args.horizon >= 1 && args.horizon <= 32);
    assert!(
        args.expand == 0 || (1..=MAX_EXPAND).contains(&args.expand),
        "--expand 只支持 0（全候选）或 1..={MAX_EXPAND}"
    );
    assert!(args.episodes >= 1 && args.episodes <= 100_000);
    assert!(args.objective == "margin" || args.objective == "misclass");
    assert!(
        args.ranker == "policy" || args.ranker == "random",
        "--ranker 只支持 policy / random"
    );
    assert!(
        args.guard_keep == "off"
            || args.guard_keep == "train"
            || args.guard_keep == "all"
            || args.guard_keep == "val",
        "--guard-keep 只支持 off / train / all / val"
    );
    assert!(
        args.cv_folds == 0 || (2..=10).contains(&args.cv_folds),
        "--cv-folds 只支持 0（关闭）或 2..=10"
    );
    assert!(
        args.guard_keep != "val" || args.cv_folds >= 2,
        "--guard-keep val 只在 --cv-folds >= 2 时有效"
    );
}
