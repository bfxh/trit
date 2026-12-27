//! 低秩结构编辑的参数与解析。

use crate::cli::Args;
use serde_json::{Value, json};

pub(crate) fn config(args: &Args) -> Value {
    let lr = &args.gen_opts.structural.lowrank;
    json!({"rank": lr.rank, "steps": lr.steps, "lr": lr.lr, "weight_decay": lr.weight_decay})
}

pub(crate) struct LowRankArgs {
    pub(crate) rank: usize,
    pub(crate) steps: usize,
    pub(crate) lr: f64,
    pub(crate) weight_decay: f64,
}

impl Default for LowRankArgs {
    fn default() -> Self {
        Self {
            rank: 64,
            steps: 100,
            lr: 0.01,
            weight_decay: 1.0,
        }
    }
}

pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    if !matches!(
        arg,
        "--lowrank-rank" | "--lowrank-steps" | "--lowrank-lr" | "--lowrank-weight-decay"
    ) {
        return false;
    }
    let raw = it.next().expect("lowrank 参数值");
    match arg {
        "--lowrank-rank" => args.gen_opts.structural.lowrank.rank = raw.parse().expect(arg),
        "--lowrank-steps" => args.gen_opts.structural.lowrank.steps = raw.parse().expect(arg),
        "--lowrank-lr" => args.gen_opts.structural.lowrank.lr = raw.parse().expect(arg),
        _ => args.gen_opts.structural.lowrank.weight_decay = raw.parse().expect(arg),
    }
    true
}

pub(crate) fn validate(args: &Args) {
    let lr = &args.gen_opts.structural.lowrank;
    assert!(
        (1..=384).contains(&lr.rank),
        "--lowrank-rank 必须在 1..=384 内"
    );
    assert!(
        (1..=10_000).contains(&lr.steps),
        "--lowrank-steps 必须在 1..=10000 内"
    );
    assert!(
        lr.lr.is_finite() && lr.lr > 0.0 && lr.lr <= 1.0,
        "--lowrank-lr 越界"
    );
    assert!(
        lr.weight_decay.is_finite() && (0.0..=100.0).contains(&lr.weight_decay),
        "--lowrank-weight-decay 越界"
    );
    if args.edit_space == "lowrank" {
        assert!(
            args.cv_folds == 0,
            "--edit-space lowrank 暂不支持 --cv-folds"
        );
        assert!(
            args.guard_keep == "off",
            "--edit-space lowrank 暂不支持 guard"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::{try_parse, validate};
    use crate::cli::Args;

    #[test]
    fn lowrank_args_defaults_and_boundaries() {
        let mut args = Args::default();
        validate(&args);
        let mut it = ["64", "100"].into_iter().map(str::to_string);
        assert!(try_parse(&mut args, "--lowrank-rank", &mut it));
        assert!(try_parse(&mut args, "--lowrank-steps", &mut it));
        let lr = &args.gen_opts.structural.lowrank;
        assert_eq!((lr.rank, lr.steps), (64, 100));
        args.edit_space = "lowrank".to_string();
        args.guard_keep = "train".to_string();
        assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
    }
}
