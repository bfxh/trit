//! `sts_beam_loop` 的命令行参数解析。

const QUERY: &str = "encoder.layer.0.attention.self.query.weight";
const DEFAULT_EPISODES: usize = 8000;
const DEFAULT_POLICY_SEED: u64 = 7;

pub(crate) struct Args {
    pub(crate) pairs: String,
    pub(crate) safetensors: String,
    pub(crate) query: String,
    pub(crate) threshold: f32,
    pub(crate) rounds: usize,
    pub(crate) beam_width: usize,
    pub(crate) horizon: usize,
    pub(crate) expand: usize,
    pub(crate) ranker: String,
    pub(crate) train_ratio: usize,
    pub(crate) cv_folds: usize,
    pub(crate) seed: u64,
    pub(crate) episodes: usize,
    pub(crate) policy_seed: u64,
    pub(crate) objective: String,
    pub(crate) guard_keep: String,
    pub(crate) out: Option<String>,
}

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
            "--out" => args.out = Some(next()),
            other => panic!("未知参数 {other}"),
        }
    }
    crate::validate::validate(&args);
    args
}
