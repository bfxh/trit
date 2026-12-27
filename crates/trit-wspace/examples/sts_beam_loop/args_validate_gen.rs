//! 泛化专项 CLI 校验。
use crate::cli::Args;
pub(crate) fn validate(args: &Args) {
    crate::args_parse::args_parse_gen::structural_args::validate(args);
    assert!(
        args.gen_opts.margin_buffer.is_finite()
            && (0.0..=1.0).contains(&args.gen_opts.margin_buffer),
        "--margin-buffer 必须在 0..=1 内"
    );
    assert!(
        !args.gen_opts.all_test || args.gen_opts.extra_train_pairs.is_some(),
        "--all-test 需要 --extra-train-pairs"
    );
    assert!(
        args.gen_opts.extra_train_pairs.is_none() || args.cv_folds == 0,
        "--extra-train-pairs 暂不支持 --cv-folds"
    );
    assert!(args.guard_keep != "val" || args.cv_folds >= 2);
    assert!(!args.guard_terminal_zero || args.guard_keep != "off");
    assert!(args.eval_pairs.is_none() || args.cv_folds == 0);
    for (name, value) in [
        ("--guard-penalty", args.guard_penalty),
        ("--guard-margin-penalty", args.guard_margin_penalty),
    ] {
        assert!(
            value.is_finite() && (0.0..=1_000_000.0).contains(&value),
            "{name} 越界"
        );
        assert!(
            value == 0.0 || args.guard_keep != "off",
            "{name} 需要 guard"
        );
    }
}
