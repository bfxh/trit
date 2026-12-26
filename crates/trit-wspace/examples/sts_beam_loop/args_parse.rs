//! `sts_beam_loop` 的命令行参数解析。

use crate::cli::Args;

impl Default for Args {
    fn default() -> Self {
        Self {
            pairs: String::new(),
            safetensors: String::new(),
            query: "encoder.layer.0.attention.self.query.weight".to_string(),
            threshold: 0.5,
            rounds: 8,
            beam_width: 4,
            horizon: 2,
            expand: 256,
            ranker: "policy".to_string(),
            train_ratio: 4,
            cv_folds: 0,
            seed: 7,
            episodes: 8000,
            policy_seed: 7,
            objective: "margin".to_string(),
            guard_keep: "off".to_string(),
            guard_penalty: 0.0,
            guard_margin_penalty: 0.0,
            guard_terminal_zero: false,
            edit_space: "weights".to_string(),
            pair_pool: 32,
            eval_pairs: None,
            out: None,
        }
    }
}

#[allow(clippy::too_many_lines)]
pub(crate) fn parse_args() -> Args {
    let mut args = Args::default();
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
            "--guard-terminal-zero" => args.guard_terminal_zero = true,
            "--edit-space" => args.edit_space = next(),
            "--pair-pool" => args.pair_pool = next().parse().expect("pair-pool"),
            "--eval-pairs" => args.eval_pairs = Some(next()),
            "--out" => args.out = Some(next()),
            other => panic!("未知参数 {other}"),
        }
    }
    crate::args_validate::validate(&args);
    args
}
