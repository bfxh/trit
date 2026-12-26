//! 编辑空间与配对基线的参数约束。

use crate::cli::Args;

pub(crate) fn validate_baseline(args: &Args) {
    assert!(
        ["weights", "bias", "pair"].contains(&args.edit_space.as_str()),
        "--edit-space 只支持 weights / bias / pair"
    );
    assert!(
        (2..=512).contains(&args.pair_pool),
        "--pair-pool 必须在 2..=512 内"
    );
    assert!(
        args.edit_space != "pair" || args.guard_penalty == 0.0 && args.guard_margin_penalty == 0.0,
        "--edit-space pair 暂不支持软惩罚"
    );
    assert!(
        args.edit_space != "pair" || args.guard_keep != "val",
        "--edit-space pair 暂不支持 --guard-keep val"
    );
}
