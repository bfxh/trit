//! `jepa_audit` 命令行参数（拆分为解析/映射子模块以满足模块预算）。

use trit_jepa::{System, TrainConfig};

pub(crate) struct Options {
    pub(crate) systems: Vec<System>,
    pub(crate) run_ood: bool,
    pub(crate) rollout_horizon: usize,
    pub(crate) rollout_weight: f32,
    pub(crate) epochs: Option<usize>,
    pub(crate) hidden: Option<usize>,
    pub(crate) latent: Option<usize>,
    pub(crate) seed: Option<u64>,
    pub(crate) var_weight: Option<f32>,
    pub(crate) lr: Option<f32>,
    pub(crate) cov_weight: Option<f32>,
    pub(crate) scheduled_sampling: Option<f32>,
    pub(crate) curriculum: bool,
    pub(crate) residual_predictor: bool,
    pub(crate) latent_norm: bool,
    pub(crate) horizon_decay: Option<f32>,
    pub(crate) horizon_power: Option<f32>,
    pub(crate) readout_weight: Option<f32>,
    pub(crate) fixed_readout_weight: Option<f32>,
    pub(crate) h16_readout_weight: Option<f32>,
    pub(crate) jump16_weight: Option<f32>,
    pub(crate) jump16_readout_weight: Option<f32>,
    pub(crate) jump16_main_readout_weight: Option<f32>,
    pub(crate) jump16_residual: bool,
    pub(crate) jump32_weight: Option<f32>,
    pub(crate) jump32_readout_weight: Option<f32>,
    pub(crate) jump32_main_readout_weight: Option<f32>,
    pub(crate) jump32_residual: bool,
    pub(crate) fixed_readout_h16_scale: Option<f32>,
    pub(crate) fixed_readout_tail_only: bool,
    pub(crate) ema_decay: Option<f32>,
}

impl Options {
    pub(crate) fn parse() -> Self {
        super::cli_parse::parse()
    }

    pub(crate) fn config(&self, input_dim: usize) -> TrainConfig {
        super::cli_config::config_for(self, input_dim)
    }

    pub(crate) fn rollout_enabled(&self) -> bool {
        self.rollout_horizon > 1 && self.rollout_weight > 0.0
    }
}
