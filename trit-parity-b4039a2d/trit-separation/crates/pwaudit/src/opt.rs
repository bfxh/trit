use pwaudit::rules::{Order, Preset};
use std::path::PathBuf;

pub struct Opt {
    pub targets: Option<PathBuf>,
    pub out: Option<PathBuf>,
    pub dict: Option<PathBuf>,
    pub rules: Option<PathBuf>,
    pub preset: Preset,
    pub mask: Option<String>,
    pub mask_max_space: u64,
    pub order: Order,
    pub score: Option<PathBuf>,
    pub freq: Option<PathBuf>,
    pub budget_tries: u64,
    pub time_limit_ms: u64,
    pub(crate) budget_ms: u64,
    pub max_ram_mb: Option<u64>,
    pub max_cost_ms: u64,
    pub jobs: usize,
    pub auth: Option<String>,
    pub expect_sha: Option<String>,
}
impl Default for Opt {
    fn default() -> Self {
        Opt {
            targets: None,
            out: None,
            dict: None,
            rules: None,
            preset: Preset::Basic,
            mask: None,
            mask_max_space: 1_000_000_000,
            order: Order::Word,
            score: None,
            freq: None,
            budget_tries: 1_000_000,
            time_limit_ms: 0,
            budget_ms: 0,
            max_ram_mb: None,
            max_cost_ms: 0,
            jobs: 1,
            auth: None,
            expect_sha: None,
        }
    }
}
