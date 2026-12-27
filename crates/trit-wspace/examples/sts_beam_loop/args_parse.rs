#[path = "args_default.rs"]
mod args_default;
#[path = "args_parse_gen.rs"]
pub(crate) mod args_parse_gen;
use crate::cli::Args;
#[allow(clippy::too_many_lines)]
pub(crate) fn parse_args() -> Args {
    let mut args = Args::default();
    let mut it = std::env::args().skip(1);
    while let Some(arg) = it.next() {
        if args_parse_gen::try_parse(&mut args, &arg, &mut it) {
            continue;
        }
        let mut next = || it.next().expect("缺少参数值");
        match arg.as_str() {
            "--pairs" => args.pairs = next(),
            "--safetensors" => args.safetensors = next(),
            "--query" => args.query = next(),
            "--threshold" => args.threshold = next().parse().expect("threshold"),
            "--eval-thresholds" => {
                args.eval_thresholds = next()
                    .split(',')
                    .map(|raw| raw.trim().parse().expect("eval-thresholds"))
                    .collect();
            }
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
