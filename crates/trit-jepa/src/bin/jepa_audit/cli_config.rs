//! Options -> TrainConfig 映射（拆分子模块）。

use super::cli::Options;
use trit_jepa::TrainConfig;

pub(crate) fn config_for(opts: &Options, input_dim: usize) -> TrainConfig {
    let mut cfg = TrainConfig::default_for(input_dim);
    if let Some(v) = opts.epochs {
        cfg.epochs = v;
    }
    if let Some(v) = opts.hidden {
        cfg.hidden = v;
    }
    if let Some(v) = opts.latent {
        cfg.latent = v;
    }
    if let Some(v) = opts.seed {
        cfg.seed = v;
    }
    if let Some(v) = opts.var_weight {
        cfg.var_weight = v;
    }
    if let Some(v) = opts.lr {
        cfg.lr = v;
    }
    if let Some(v) = opts.cov_weight {
        cfg.rollout.cov_weight = v;
    }
    if let Some(v) = opts.scheduled_sampling {
        cfg.rollout.scheduled_sampling = v;
    }
    if let Some(v) = opts.ema_decay {
        cfg.rollout.ema_decay = v;
    }
    if opts.latent_norm {
        cfg.rollout.latent_norm = true;
    }
    if let Some(v) = opts.horizon_decay {
        cfg.rollout.horizon_decay = v;
    }
    if let Some(v) = opts.horizon_power {
        cfg.rollout.horizon_power = v;
    }
    if let Some(v) = opts.readout_weight {
        cfg.readout.readout_weight = v;
    }
    if let Some(v) = opts.fixed_readout_weight {
        cfg.readout.fixed_readout_weight = v;
    }
    if let Some(v) = opts.h16_readout_weight {
        cfg.readout.h16_readout_weight = v;
    }
    if let Some(v) = opts.jump16_weight {
        cfg.readout.jump16_weight = v;
    }
    if let Some(v) = opts.jump16_readout_weight {
        cfg.readout.jump16_readout_weight = v;
    }
    if let Some(v) = opts.jump16_main_readout_weight {
        cfg.readout.jump16_main_readout_weight = v;
    }
    if opts.jump16_residual {
        cfg.readout.jump16_residual = true;
    }
    if let Some(v) = opts.jump32_weight {
        cfg.readout.jump32_weight = v;
    }
    if let Some(v) = opts.jump32_readout_weight {
        cfg.readout.jump32_readout_weight = v;
    }
    if let Some(v) = opts.jump32_main_readout_weight {
        cfg.readout.jump32_main_readout_weight = v;
    }
    if opts.jump32_residual {
        cfg.readout.jump32_residual = true;
    }
    if let Some(v) = opts.fixed_readout_h16_scale {
        cfg.readout.fixed_readout_h16_scale = v;
    }
    if opts.fixed_readout_tail_only {
        cfg.readout.fixed_readout_tail_only = true;
    }
    cfg.rollout.curriculum = opts.curriculum;
    cfg.rollout.residual_predictor = opts.residual_predictor;
    cfg
}
