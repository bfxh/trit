//! 编辑空间与配对基线的参数约束。

pub(crate) fn validate_baseline(args: &crate::cli::Args) {
    assert!(
        ["weights", "bias", "pair", "row", "lowrank", "block"].contains(&args.edit_space.as_str()),
        "--edit-space 只支持 weights / bias / pair / row / lowrank / block"
    );
    assert!(
        (2..=512).contains(&args.pair_pool),
        "--pair-pool 必须在 2..=512 内"
    );
    crate::args_validate_row::validate(args);
    assert!(
        args.edit_space != "pair" || args.guard_penalty == 0.0 && args.guard_margin_penalty == 0.0,
        "--edit-space pair 暂不支持软惩罚"
    );
    assert!(
        args.edit_space != "pair" || args.guard_keep != "val",
        "--edit-space pair 暂不支持 --guard-keep val"
    );
}
