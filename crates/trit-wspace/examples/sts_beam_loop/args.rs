#[path = "gen_args.rs"]
mod gen_args;
pub(crate) use crate::args_parse::parse_args;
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
    pub(crate) guard_terminal_zero: bool,
    pub(crate) edit_space: String,
    pub(crate) pair_pool: usize,
    pub(crate) gen_opts: gen_args::GenArgs,
    pub(crate) eval_pairs: Option<String>,
    pub(crate) out: Option<String>,
}
