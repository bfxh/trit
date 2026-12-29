//! Rollout-consistent JEPA 训练：对预测器做 K 步 BPTT，让递归 `g^h(e(x_t))`
//! 直接对齐 EMA 目标编码器给出的未来状态 latent，缓解一步训练后的潜空间分布偏移。
//!
//! 长 horizon 稳定化开关（全部默认关闭，保证旧结果可复现）：
//! - `TrainConfig::cov_weight`：VICReg 风格的潜空间协方差去相关惩罚，防维度坍塌；
//! - `TrainConfig::scheduled_sampling`：训练时按 epoch 线性升温，把部分预测输入
//!   替换为 EMA 目标编码器的教师 latent（stop-gradient），缓解 exposure bias；
//! - `TrainConfig::curriculum`：按 epoch 把 rollout horizon 从短逐步升到配置的 K。

use crate::eval::fit_ridge;
use crate::model::{Jepa, LinearHead, Mlp, MlpOpt, SplitMix, TrainConfig};
use crate::sim::{Dataset, Sample};
use std::collections::BTreeMap;

use crate::train::{TrainReport, train_jepa};

/// 在数据集 train split 上训练 rollout-consistent JEPA。
///
/// `horizon` 为递归步数 K（<=1 时退回普通一步训练）；`rollout_weight` 是
/// K>=2 步损失相对一步损失的权重，总损失为
/// `(1-cos_1) + weight * mean_{h=2..K} MSE(z_h, tgt_h) + var + cov`。
/// 一步继续用 cosine（方向对齐）；多步改用 MSE，因为 cosine 不约束 latent
/// 的尺度/偏移，滚两步后尺度和均值漂移会让一步 readout 失配（实测小模型
/// 在随机种子下会因此出现 h2 负 R² 崩溃），MSE 同时约束方向与尺度。
#[must_use]
pub fn train_jepa_rollout(
    dataset: &Dataset,
    cfg: &TrainConfig,
    horizon: usize,
    rollout_weight: f32,
) -> (Jepa, TrainReport) {
    let horizon = horizon.max(1);
    if horizon == 1 || rollout_weight <= 0.0 {
        return train_jepa(dataset, cfg);
    }
    let initial_h = if cfg.rollout.curriculum {
        stage_horizon(0, cfg.epochs, horizon)
    } else {
        horizon
    };
    let mut windows = build_windows(&dataset.train, initial_h);
    let mut windows_h = initial_h;
    let mut model = Jepa::new(dataset.dim, cfg);
    let mut opts = (
        MlpOpt::new(&model.encoder, cfg.lr),
        MlpOpt::new(&model.predictor, cfg.lr),
    );
    let mut rng = SplitMix::new(cfg.seed ^ 0xD1B5_4A32_D192_ED03);
    let mut readout = (cfg.readout.readout_weight > 0.0).then(|| {
        (0..horizon)
            .map(|_| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()))
            .collect::<Vec<_>>()
    });
    let mut fixed_readout = (cfg.readout.fixed_readout_weight > 0.0)
        .then(|| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()));
    let mut h16_readout = (cfg.readout.h16_readout_weight > 0.0)
        .then(|| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()));
    let mut order: Vec<usize> = (0..windows.len()).collect();
    let mut last = TrainReport {
        latent_cos: 0.0,
        var_loss: 0.0,
        total_loss: 0.0,
        steps: 0,
    };
    for epoch in 0..cfg.epochs {
        let stage_h = if cfg.rollout.curriculum {
            stage_horizon(epoch, cfg.epochs, horizon)
        } else {
            horizon
        };
        if stage_h != windows_h {
            windows = build_windows(&dataset.train, stage_h);
            windows_h = stage_h;
            order = (0..windows.len()).collect();
        }
        let batch_size = cfg.batch_size.max(2).min(windows.len());
        // 按 epoch 线性升温；最后一轮达到配置的最大教师强制概率。
        let ss_prob = cfg.rollout.scheduled_sampling.clamp(0.0, 1.0)
            * (epoch as f32 / cfg.epochs.saturating_sub(1).max(1) as f32);
        let target_scale = cfg.readout.fixed_readout_h16_scale.max(0.0);
        let h16_scale = if cfg.readout.fixed_readout_tail_only {
            // h16 只在课程最后 25% 阶段存在；在最后阶段内从 1.0 线性升到目标倍数。
            let start = cfg.epochs * 3 / 4;
            let span = (cfg.epochs - start).max(1) as f32;
            let p = ((epoch + 1).saturating_sub(start) as f32 / span).clamp(0.0, 1.0);
            1.0 + (target_scale - 1.0) * p
        } else {
            target_scale
        };
        rng.shuffle(&mut order);
        let mut epoch_cos = 0.0f32;
        let mut epoch_var = 0.0f32;
        let mut epoch_n = 0usize;
        for chunk in order.chunks(batch_size) {
            if chunk.len() < 2 {
                continue;
            }
            let (cos_sum, var_sum, loss_sum) = batch_step(
                &mut model,
                &windows,
                chunk,
                cfg,
                stage_h,
                rollout_weight,
                ss_prob,
                &mut opts,
                &mut rng,
                readout.as_mut(),
                fixed_readout.as_mut(),
                h16_readout.as_mut(),
                h16_scale,
            );
            last.steps += 1;
            epoch_cos += cos_sum;
            epoch_var += var_sum;
            epoch_n += chunk.len();
            last.total_loss = loss_sum / chunk.len() as f32;
        }
        if epoch_n > 0 {
            last.latent_cos = epoch_cos / epoch_n as f32;
            last.var_loss = epoch_var / epoch_n as f32;
        }
    }
    model.joint_readout = fixed_readout;
    model.h16_readout = h16_readout;
    if cfg.readout.jump16_weight > 0.0 && horizon >= 16 {
        model.jump16 = Some(train_jump_target(
            &mut model,
            dataset,
            cfg,
            16,
            cfg.readout.jump16_weight,
            cfg.readout.jump16_readout_weight,
            cfg.readout.jump16_main_readout_weight,
            cfg.readout.jump16_residual,
        ));
    }
    if cfg.readout.jump32_weight > 0.0 {
        model.jump32 = Some(train_jump_target(
            &mut model,
            dataset,
            cfg,
            32,
            cfg.readout.jump32_weight,
            cfg.readout.jump32_readout_weight,
            cfg.readout.jump32_main_readout_weight,
            cfg.readout.jump32_residual,
        ));
    }
    (model, last)
}

mod steps;
pub(crate) use steps::*;

#[cfg(test)]
mod tests;
