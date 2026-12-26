//! `sts_beam_loop` 的命令行参数类型；解析与校验在 `args.rs`。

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
    pub(crate) guard_penalty: f64,
    pub(crate) guard_margin_penalty: f64,
    pub(crate) out: Option<String>,
}

pub(crate) use crate::args::parse_args;
