//! `sts_beam_loop` 的命令行解析与参数校验。

use crate::cli::Args;

const QUERY: &str = "encoder.layer.0.attention.self.query.weight";
const DEFAULT_EPISODES: usize = 8000;
const DEFAULT_POLICY_SEED: u64 = 7;
const MAX_EXPAND: usize = 4096;

#[allow(clippy::too_many_lines)]
pub(crate) fn parse_args() -> Args {
    let mut args = Args {
        pairs: String::new(),
        safetensors: String::new(),
        query: QUERY.to_string(),
        threshold: 0.5,
        rounds: 8,
        beam_width: 4,
        horizon: 2,
        expand: 256,
        ranker: "policy".to_string(),
        train_ratio: 4,
        cv_folds: 0,
        seed: 7,
        episodes: DEFAULT_EPISODES,
        policy_seed: DEFAULT_POLICY_SEED,
        objective: "margin".to_string(),
        guard_keep: "off".to_string(),
        guard_penalty: 0.0,
        guard_margin_penalty: 0.0,
        out: None,
    };
    let mut it = std::env::args().skip(1);
    while let Some(arg) = it.next() {
        let mut next = || it.next().expect("缺少参数值");
        match arg.as_str() {
            "--pairs" => args.pairs = next(),
            "--safetensors" => args.safetensors = next(),
            "--query" => args.query = next(),
            "--threshold" => args.threshold = next().parse().expect("threshold"),
            "--rounds" => args.rounds = next().parse().expect("rounds"),
            "--beam-width" => args.beam_width = next().parse().expect("beam-width"),
            "--horizon" => args.horizon = next().parse().expect("horizon"),
            "--expand" => args.expand = next().parse().expect("expand"),
            "--ranker" => args.ranker = next(),
            "--train-ratio" => args.train_ratio = next().parse().expect("train-ratio"),
            "--cv-folds" => args.cv_folds = next().parse().expect("cv-folds"),
            "--seed" => args.seed = next().parse().expect("seed"),
            "--episodes" => args.episodes = next().parse().expect("episodes"),
            "--policy-seed" => args.policy_seed = next().parse().expect("policy-seed"),
            "--objective" => args.objective = next(),
            "--guard-keep" => args.guard_keep = next(),
            "--guard-penalty" => args.guard_penalty = next().parse().expect("guard-penalty"),
            "--guard-margin-penalty" => {
                args.guard_margin_penalty = next().parse().expect("guard-margin-penalty");
            }
            "--out" => args.out = Some(next()),
            other => panic!("未知参数 {other}"),
        }
    }
    validate(&args);
    args
}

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
}
