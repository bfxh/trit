//! `sts_beam_loop` 的参数校验。

use crate::cli::Args;

const MAX_EXPAND: usize = 4096;
pub(crate) fn validate(args: &Args) {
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
    assert!(args.objective == "margin" || args.objective == "misclass");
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
    assert!(
        args.guard_keep != "val" || args.cv_folds >= 2,
        "--guard-keep val 只在 --cv-folds >= 2 时有效"
    );
    assert!(
        !args.guard_terminal_zero || args.guard_keep != "off",
        "--guard-terminal-zero 需要 --guard-keep 非 off"
    );
    assert!(
        args.eval_pairs.is_none() || args.cv_folds == 0,
        "--eval-pairs 暂不支持 --cv-folds"
    );
    for (name, value) in [
        ("--guard-penalty", args.guard_penalty),
        ("--guard-margin-penalty", args.guard_margin_penalty),
    ] {
        assert!(
            value.is_finite() && (0.0..=1_000_000.0).contains(&value),
            "{name} 必须在 0..=1e6 内"
        );
        assert!(
            value == 0.0 || args.guard_keep != "off",
            "{name} > 0 需要 --guard-keep 非 off"
        );
    }
    crate::args_validate_baseline::validate_baseline(args);
}
