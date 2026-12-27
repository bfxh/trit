//! 块对角低秩结构编辑的参数与解析。

use crate::cli::Args;
use serde_json::{Value, json};

pub(crate) fn config(args: &Args) -> Value {
    let b = &args.gen_opts.structural.block;
    json!({
        "blocks": b.blocks,
        "rank": b.rank,
        "steps": b.steps,
        "lr": b.lr,
        "weight_decay": b.weight_decay,
    })
}

pub(crate) struct BlockArgs {
    pub(crate) blocks: usize,
    pub(crate) rank: usize,
    pub(crate) steps: usize,
    pub(crate) lr: f64,
    pub(crate) weight_decay: f64,
}

impl Default for BlockArgs {
    fn default() -> Self {
        Self {
            blocks: 4,
            rank: 8,
            steps: 100,
            lr: 0.01,
            weight_decay: 1.0,
        }
    }
}

pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    if !matches!(
        arg,
        "--block-count" | "--block-rank" | "--block-steps" | "--block-lr" | "--block-weight-decay"
    ) {
        return false;
    }
    let raw = it.next().expect("block 参数值");
    let block = &mut args.gen_opts.structural.block;
    match arg {
        "--block-count" => block.blocks = raw.parse().expect(arg),
        "--block-rank" => block.rank = raw.parse().expect(arg),
        "--block-steps" => block.steps = raw.parse().expect(arg),
        "--block-lr" => block.lr = raw.parse().expect(arg),
        _ => block.weight_decay = raw.parse().expect(arg),
    }
    true
}

pub(crate) fn validate(args: &Args) {
    let block = &args.gen_opts.structural.block;
    assert!(
        (1..=384).contains(&block.blocks) && 384 % block.blocks == 0,
        "--block-count 必须整除 384"
    );
    assert!(
        (1..=384 / block.blocks).contains(&block.rank),
        "--block-rank 必须在 1..=384/--block-count 内"
    );
    assert!(
        (1..=10_000).contains(&block.steps),
        "--block-steps 必须在 1..=10000 内"
    );
    assert!(
        block.lr.is_finite() && block.lr > 0.0 && block.lr <= 1.0,
        "--block-lr 越界"
    );
    assert!(
        block.weight_decay.is_finite() && (0.0..=100.0).contains(&block.weight_decay),
        "--block-weight-decay 越界"
    );
    if args.edit_space == "block" {
        assert!(args.cv_folds == 0, "--edit-space block 暂不支持 --cv-folds");
        assert!(
            args.guard_keep == "off",
            "--edit-space block 暂不支持 guard"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::{try_parse, validate};
    use crate::cli::Args;

    #[test]
    fn block_args_defaults_and_boundaries() {
        let mut args = Args::default();
        validate(&args);
        let mut it = ["8", "4", "50"].into_iter().map(str::to_string);
        assert!(try_parse(&mut args, "--block-count", &mut it));
        assert!(try_parse(&mut args, "--block-rank", &mut it));
        assert!(try_parse(&mut args, "--block-steps", &mut it));
        let block = &args.gen_opts.structural.block;
        assert_eq!((block.blocks, block.rank, block.steps), (8, 4, 50));
        args.edit_space = "block".to_string();
        args.guard_keep = "train".to_string();
        assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
    }
}
