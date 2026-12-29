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
    let initial_h = if cfg.curriculum {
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
    let mut readout = (cfg.readout_weight > 0.0).then(|| {
        (0..horizon)
            .map(|_| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()))
            .collect::<Vec<_>>()
    });
    let mut fixed_readout = (cfg.fixed_readout_weight > 0.0)
        .then(|| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()));
    let mut h16_readout = (cfg.h16_readout_weight > 0.0)
        .then(|| LinearHead::new(dataset.dim, cfg.latent, cfg.lr, &mut || rng.unit_f32()));
    let mut order: Vec<usize> = (0..windows.len()).collect();
    let mut last = TrainReport {
        latent_cos: 0.0,
        var_loss: 0.0,
        total_loss: 0.0,
        steps: 0,
    };
    for epoch in 0..cfg.epochs {
        let stage_h = if cfg.curriculum {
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
        let ss_prob = cfg.scheduled_sampling.clamp(0.0, 1.0)
            * (epoch as f32 / cfg.epochs.saturating_sub(1).max(1) as f32);
        let target_scale = cfg.fixed_readout_h16_scale.max(0.0);
        let h16_scale = if cfg.fixed_readout_tail_only {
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
    if cfg.jump16_weight > 0.0 && horizon >= 16 {
        model.jump16 = Some(train_jump_target(
            &mut model,
            dataset,
            cfg,
            16,
            cfg.jump16_weight,
            cfg.jump16_readout_weight,
            cfg.jump16_main_readout_weight,
            cfg.jump16_residual,
        ));
    }
    if cfg.jump32_weight > 0.0 {
        model.jump32 = Some(train_jump_target(
            &mut model,
            dataset,
            cfg,
            32,
            cfg.jump32_weight,
            cfg.jump32_readout_weight,
            cfg.jump32_main_readout_weight,
            cfg.jump32_residual,
        ));
    }
    (model, last)
}

/// 课程学习阶段 horizon：K>=16 时走 4→8→16（50%/25%/25% epochs），
/// K>=8 时走 4→8（65%/35% epochs），否则恒定。短阶段会重建对应窗口，
/// 避免因为最大窗口数不足而少看训练起点。
fn stage_horizon(epoch: usize, epochs: usize, max_horizon: usize) -> usize {
    if max_horizon >= 16 {
        let p = epoch as f32 / epochs.max(1) as f32;
        let s4 = (max_horizon / 4).max(1);
        let s8 = (max_horizon / 2).max(1);
        if p < 0.5 {
            s4
        } else if p < 0.75 {
            s8
        } else {
            max_horizon
        }
    } else if max_horizon >= 8 {
        let p = epoch as f32 / epochs.max(1) as f32;
        if p < 0.65 {
            (max_horizon / 2).max(1)
        } else {
            max_horizon
        }
    } else {
        max_horizon
    }
}

struct Window {
    x: Vec<f32>,
    targets: Vec<Vec<f32>>,
}

fn build_windows(train: &[Sample], horizon: usize) -> Vec<Window> {
    let mut by_group: BTreeMap<usize, Vec<usize>> = BTreeMap::new();
    for (i, s) in train.iter().enumerate() {
        by_group.entry(s.group).or_default().push(i);
    }
    let mut out = Vec::new();
    for idxs in by_group.values() {
        if idxs.len() < horizon {
            continue;
        }
        for start in 0..=(idxs.len() - horizon) {
            let x = to_f32(&train[idxs[start]].x_norm);
            let targets = (0..horizon)
                .map(|h| to_f32(&train[idxs[start + h]].y_norm))
                .collect();
            out.push(Window { x, targets });
        }
    }
    out
}

struct Trace {
    x: Vec<f32>,
    zs: Vec<Vec<f32>>,
    states: Vec<Vec<f32>>,
    pred_inputs: Vec<Vec<f32>>,
    pred_cuts: Vec<bool>,
    grads: Vec<Vec<f32>>,
}

/// 训练独立 `target_h` 步跳跃预测器：主 JEPA 训练结束后，固定 encoder/target，
/// 预测 `target_latent(x_{t+target_h})`（stop-gradient），不干扰主 predictor。
/// 可额外对齐 target 空间固定一步读出与主 rollout 一步读出。
#[allow(clippy::too_many_arguments)]
fn train_jump_target(
    model: &mut Jepa,
    dataset: &Dataset,
    cfg: &TrainConfig,
    target_h: usize,
    latent_weight: f32,
    readout_weight: f32,
    main_readout_weight: f32,
    residual: bool,
) -> Mlp {
    let windows = build_windows(&dataset.train, target_h);
    let mut inputs = Vec::with_capacity(windows.len());
    let mut targets = Vec::with_capacity(windows.len());
    let mut state_targets = Vec::with_capacity(windows.len());
    for w in &windows {
        let z0 = model.encode(&w.x);
        let tgt = model.target_latent(&w.targets[target_h - 1]);
        inputs.push(z0);
        targets.push(tgt);
        state_targets.push(w.targets[target_h - 1].clone());
    }
    // 固定一步读出：与 rollout_jump16_readout 的 fixed 口径完全一致，
    // 在 target latent 空间拟合 ridge（target_latent(y)->y），训练 jump 时冻结。
    let mut readout_weights: Vec<Vec<f32>> = Vec::new();
    let mut readout_bias: Vec<f32> = Vec::new();
    if readout_weight > 0.0 {
        let (tx, ty) = target_latent_pairs(model, &dataset.train);
        let (vx, vy) = target_latent_pairs(model, &dataset.val);
        let ridge = fit_ridge(&tx, &ty, &vx, &vy);
        readout_weights = ridge
            .fits
            .iter()
            .map(|fit| fit.coefficients.iter().map(|&v| v as f32).collect())
            .collect();
        readout_bias = ridge.fits.iter().map(|fit| fit.intercept as f32).collect();
    }
    // 主 rollout 一步读出：predict(encode(x_t)) -> y_next，与 rollout.rs 的
    // jepa_readout 完全一致；用于把 jump 输出接回主 rollout。
    let mut main_readout_weights: Vec<Vec<f32>> = Vec::new();
    let mut main_readout_bias: Vec<f32> = Vec::new();
    if main_readout_weight > 0.0 {
        let (tx, ty) = main_rollout_pairs(model, &dataset.train);
        let (vx, vy) = main_rollout_pairs(model, &dataset.val);
        let ridge = fit_ridge(&tx, &ty, &vx, &vy);
        main_readout_weights = ridge
            .fits
            .iter()
            .map(|fit| fit.coefficients.iter().map(|&v| v as f32).collect())
            .collect();
        main_readout_bias = ridge.fits.iter().map(|fit| fit.intercept as f32).collect();
    }
    let seed_salt = if target_h == 16 {
        0x6A55_16D1_7E57_0001
    } else {
        0x6A55_16D1_7E57_0001 ^ (target_h as u64).wrapping_mul(0x9E37_79B9_7F4A_7C15)
    };
    let mut rng = SplitMix::new(cfg.seed ^ seed_salt);
    let mut jump = Mlp::new(&[cfg.latent, cfg.hidden, cfg.latent], &mut || {
        rng.unit_f32()
    });
    let mut opt = MlpOpt::new(&jump, cfg.lr);
    let mut order: Vec<usize> = (0..inputs.len()).collect();
    let batch = cfg.batch_size.max(2).min(inputs.len().max(1));
    let dim = cfg.latent.max(1) as f32;
    for _ in 0..cfg.epochs {
        rng.shuffle(&mut order);
        for chunk in order.chunks(batch) {
            if chunk.is_empty() {
                continue;
            }
            let b = chunk.len() as f32;
            for &idx in chunk {
                let delta = jump.forward(&inputs[idx]);
                let pred: Vec<f32> = if residual {
                    delta
                        .iter()
                        .zip(&inputs[idx])
                        .map(|(&d, &x)| d + x)
                        .collect()
                } else {
                    delta
                };
                let tgt = &targets[idx];
                let mut gout = vec![0.0f32; pred.len()];
                for d in 0..pred.len() {
                    let diff = pred[d] - tgt[d];
                    gout[d] = latent_weight * 2.0 * diff / (dim * b);
                }
                let st = &state_targets[idx];
                if !readout_weights.is_empty() {
                    let state_dim = readout_weights.first().map_or(0, Vec::len).max(1) as f32;
                    for (d, &bias) in readout_bias.iter().enumerate() {
                        let row = &readout_weights[d];
                        let dot: f32 = row.iter().zip(&pred).map(|(&w, &z)| w * z).sum();
                        let diff = dot + bias - st[d];
                        let g = readout_weight * 2.0 * diff / (state_dim * b);
                        for (c, &w) in row.iter().enumerate() {
                            gout[c] += g * w;
                        }
                    }
                }
                add_readout_grad(
                    &pred,
                    st,
                    &main_readout_weights,
                    &main_readout_bias,
                    main_readout_weight,
                    b,
                    &mut gout,
                );
                let _ = jump.backward(&gout);
            }
            jump.step(&mut opt);
        }
    }
    jump
}

/// 把冻结线性读出（weights[state][latent] + bias）对 state 目标的 MSE
/// 梯度累加到 jump latent 的 `gout` 上。
fn add_readout_grad(
    pred: &[f32],
    state_target: &[f32],
    weights: &[Vec<f32>],
    bias: &[f32],
    weight: f32,
    batch: f32,
    gout: &mut [f32],
) {
    if weights.is_empty() || weight <= 0.0 {
        return;
    }
    // 与第八轮 target 固定读出保持同一缩放：分母用 latent 维（pred.len()）。
    let scale_dim = pred.len().max(1) as f32;
    for (d, &bias_d) in bias.iter().enumerate() {
        let row = &weights[d];
        let dot: f32 = row.iter().zip(pred).map(|(&w, &z)| w * z).sum();
        let diff = dot + bias_d - state_target[d];
        let g = weight * 2.0 * diff / (scale_dim * batch);
        for (c, &w) in row.iter().enumerate() {
            gout[c] += g * w;
        }
    }
}

/// 主 rollout 一步读出用的 latent -> state 对：
/// `predict(encode(x_t)) -> y_norm`（与 `rollout::predicted_latents` 同口径）。
fn main_rollout_pairs(model: &mut Jepa, samples: &[Sample]) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
    let mut xs = Vec::with_capacity(samples.len());
    let mut ys = Vec::with_capacity(samples.len());
    for s in samples {
        let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
        let z0 = model.encode(&x);
        let z = model.predict(&z0);
        xs.push(z.into_iter().map(f64::from).collect());
        ys.push(s.y_norm.clone());
    }
    (xs, ys)
}

/// 拟合固定一步读出用的 target latent -> state 对。
fn target_latent_pairs(model: &mut Jepa, samples: &[Sample]) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
    let mut xs = Vec::with_capacity(samples.len());
    let mut ys = Vec::with_capacity(samples.len());
    for s in samples {
        let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
        let z = model.target_latent(&y);
        xs.push(z.into_iter().map(f64::from).collect());
        ys.push(s.y_norm.clone());
    }
    (xs, ys)
}

/// 返回长度 `horizon+1` 的权重表（索引 1..=horizon；索引 1 不使用）。
fn horizon_weights(cfg: &TrainConfig, horizon: usize, rollout_weight: f32) -> Vec<f32> {
    let mut weights = vec![0.0f32; horizon + 1];
    if cfg.horizon_power > 0.0 || cfg.horizon_decay > 0.0 {
        // 保持 K=4 时每步 weight/3 的短 horizon 权重；h>4 衰减。
        let base = rollout_weight / 3.0;
        for (h, slot) in weights.iter_mut().enumerate().take(horizon + 1).skip(2) {
            *slot = if h <= 4 {
                base
            } else if cfg.horizon_power > 0.0 {
                base * (4.0 / h as f32).powf(cfg.horizon_power)
            } else {
                base * cfg.horizon_decay.powi(h as i32 - 4)
            };
        }
    } else {
        let w = rollout_weight / (horizon - 1).max(1) as f32;
        for slot in weights.iter_mut().take(horizon + 1).skip(2) {
            *slot = w;
        }
    }
    weights
}

#[allow(clippy::too_many_arguments)]
fn batch_step(
    model: &mut Jepa,
    windows: &[Window],
    chunk: &[usize],
    cfg: &TrainConfig,
    horizon: usize,
    rollout_weight: f32,
    ss_prob: f32,
    opts: &mut (MlpOpt, MlpOpt),
    rng: &mut SplitMix,
    readout: Option<&mut Vec<LinearHead>>,
    fixed_readout: Option<&mut LinearHead>,
    h16_readout: Option<&mut LinearHead>,
    h16_scale: f32,
) -> (f32, f32, f32) {
    let b = chunk.len() as f32;
    let mut traces: Vec<Trace> = Vec::with_capacity(chunk.len());
    let mut cos1_sum = 0.0f32;
    let mut pred_loss_sum = 0.0f32;
    let multi_weights = horizon_weights(cfg, horizon, rollout_weight);
    for &idx in chunk {
        let w = &windows[idx];
        let mut zs = Vec::with_capacity(horizon + 1);
        let z = model.encode(&w.x);
        zs.push(z.clone());
        let mut pred_inputs = Vec::with_capacity(horizon);
        let mut pred_cuts = Vec::with_capacity(horizon);
        for h in 1..=horizon {
            // scheduled sampling：h>=2 时以概率 ss_prob 用教师 latent 替换上一步预测。
            // 教师输入是 EMA target encoder 的 stop-gradient 输出；梯度不穿过替换点。
            let use_teacher = h >= 2 && ss_prob > 0.0 && rng.unit_f32() < ss_prob;
            let input = if use_teacher {
                model.target_latent(&w.targets[h - 2])
            } else {
                zs[h - 1].clone()
            };
            pred_cuts.push(use_teacher);
            let z_next = model.predict(&input);
            pred_inputs.push(input);
            zs.push(z_next);
        }
        let mut grads = vec![Vec::new(); horizon + 1];
        for item in &mut grads {
            *item = vec![0.0f32; cfg.latent];
        }
        for h in 1..=horizon {
            let tgt = model.target_latent(&w.targets[h - 1]);
            let loss_w = if h == 1 { 1.0 } else { multi_weights[h] };
            if h == 1 {
                let (cos, g) = cos_loss_grad(&zs[h], &tgt);
                cos1_sum += cos;
                pred_loss_sum += 1.0 - cos;
                for (dst, &src) in grads[h].iter_mut().zip(&g) {
                    *dst += src / b;
                }
            } else {
                let d = cfg.latent.max(1) as f32;
                let mut mse = 0.0f32;
                for (dst, (&z, &t)) in grads[h].iter_mut().zip(zs[h].iter().zip(&tgt)) {
                    let diff = z - t;
                    mse += diff * diff / d;
                    *dst += loss_w * 2.0 * diff / d / b;
                }
                pred_loss_sum += loss_w * mse;
            }
        }
        traces.push(Trace {
            x: w.x.clone(),
            zs,
            states: w.targets[..horizon].to_vec(),
            pred_inputs,
            pred_cuts,
            grads,
        });
    }
    let mut readout_loss_sum = 0.0f32;
    if let Some(heads) = readout {
        let hf = horizon.max(1) as f32;
        let dim = traces.first().map_or(1, |t| t.states[0].len().max(1)) as f32;
        let scale = cfg.readout_weight / (b * hf);
        for trace in &mut traces {
            for h in 1..=horizon {
                let head = &mut heads[h - 1];
                let pred = head.forward(&trace.zs[h]);
                let tgt = &trace.states[h - 1];
                let mut gout = vec![0.0f32; pred.len()];
                let mut mse = 0.0f32;
                for d in 0..pred.len() {
                    let diff = pred[d] - tgt[d];
                    mse += diff * diff / dim;
                    gout[d] = scale * 2.0 * diff / dim;
                }
                readout_loss_sum += cfg.readout_weight * mse / (b * hf);
                let gz = head.backward(&gout);
                for (dst, &src) in trace.grads[h].iter_mut().zip(&gz) {
                    *dst += src;
                }
            }
        }
        for head in heads.iter_mut() {
            head.step();
        }
    }
    let mut fixed_loss_sum = 0.0f32;
    if let Some(head) = fixed_readout {
        let hf = horizon.max(1) as f32;
        let dim = traces.first().map_or(1, |t| t.states[0].len().max(1)) as f32;
        for trace in &mut traces {
            for h in 1..=horizon {
                let weight = cfg.fixed_readout_weight * if h >= 16 { h16_scale } else { 1.0 };
                let scale = weight / (b * hf);
                let pred = head.forward(&trace.zs[h]);
                let tgt = &trace.states[h - 1];
                let mut gout = vec![0.0f32; pred.len()];
                let mut mse = 0.0f32;
                for d in 0..pred.len() {
                    let diff = pred[d] - tgt[d];
                    mse += diff * diff / dim;
                    gout[d] = scale * 2.0 * diff / dim;
                }
                fixed_loss_sum += weight * mse / (b * hf);
                let gz = head.backward(&gout);
                for (dst, &src) in trace.grads[h].iter_mut().zip(&gz) {
                    *dst += src;
                }
            }
        }
        head.step();
    }
    let mut h16_loss_sum = 0.0f32;
    if let Some(head) = h16_readout
        && horizon >= 16
    {
        let dim = traces.first().map_or(1, |t| t.states[0].len().max(1)) as f32;
        let scale = cfg.h16_readout_weight / b;
        for trace in &mut traces {
            let pred = head.forward(&trace.zs[16]);
            let tgt = &trace.states[15];
            let mut gout = vec![0.0f32; pred.len()];
            let mut mse = 0.0f32;
            for d in 0..pred.len() {
                let diff = pred[d] - tgt[d];
                mse += diff * diff / dim;
                gout[d] = scale * 2.0 * diff / dim;
            }
            h16_loss_sum += cfg.h16_readout_weight * mse / b;
            let gz = head.backward(&gout);
            for (dst, &src) in trace.grads[16].iter_mut().zip(&gz) {
                *dst += src;
            }
        }
        head.step();
    }
    let (var_sum, cov_sum) = add_variance_cov_grad(&mut traces, cfg, b);
    for trace in &mut traces {
        for h in (1..=horizon).rev() {
            let _ = model.predict(&trace.pred_inputs[h - 1]);
            let g_in = model.predictor_backward(&trace.grads[h]);
            if h == 1 {
                for (dst, &src) in trace.grads[0].iter_mut().zip(&g_in) {
                    *dst += src;
                }
            } else if !trace.pred_cuts[h - 1] {
                for (dst, &src) in trace.grads[h - 1].iter_mut().zip(&g_in) {
                    *dst += src;
                }
            }
        }
        model.encode(&trace.x);
        model.encode_backward(&trace.grads[0]);
    }
    model.encoder.step(&mut opts.0);
    model.predictor.step(&mut opts.1);
    model.target.ema_from(&model.encoder, cfg.ema_decay);
    let pred_loss = pred_loss_sum / b;
    let d = cfg.latent.max(1) as f32;
    let var_loss = (cfg.var_weight * var_sum + cfg.cov_weight * cov_sum) / d;
    (
        cos1_sum,
        var_loss * b,
        (pred_loss + var_loss + readout_loss_sum + fixed_loss_sum + h16_loss_sum) * b,
    )
}

/// 对 batch 的 encoder latent（z0）加方差下界惩罚 + VICReg 协方差去相关惩罚。
/// 返回 `(variance_penalty, off_diagonal_covariance_penalty)`。
fn add_variance_cov_grad(traces: &mut [Trace], cfg: &TrainConfig, b: f32) -> (f32, f32) {
    let d = cfg.latent.max(1) as f32;
    let mut var_sum = 0.0f32;
    let mut means = vec![0.0f32; cfg.latent];
    for trace in traces.iter() {
        for j in 0..cfg.latent {
            means[j] += trace.zs[0][j];
        }
    }
    for m in &mut means {
        *m /= b;
    }
    let mut stds = vec![0.0f32; cfg.latent];
    for trace in traces.iter() {
        for j in 0..cfg.latent {
            let diff = trace.zs[0][j] - means[j];
            stds[j] += diff * diff;
        }
    }
    for j in 0..cfg.latent {
        stds[j] = (stds[j] / b).sqrt().max(1e-4);
        let gap = cfg.var_margin - stds[j];
        if gap > 0.0 {
            var_sum += gap * gap;
            let coef = -2.0 * cfg.var_weight / d * gap / (b * stds[j]);
            for trace in traces.iter_mut() {
                trace.grads[0][j] += coef * (trace.zs[0][j] - means[j]);
            }
        }
    }
    if cfg.cov_weight <= 0.0 || cfg.latent < 2 {
        return (var_sum, 0.0);
    }
    // 中心化协方差 C_ij = (1/b) Σ u_ki u_kj；只惩罚 i != j 的非对角项。
    let mut cov = vec![vec![0.0f32; cfg.latent]; cfg.latent];
    for trace in traces.iter() {
        for i in 0..cfg.latent {
            let ui = trace.zs[0][i] - means[i];
            for j in (i + 1)..cfg.latent {
                let uj = trace.zs[0][j] - means[j];
                cov[i][j] += ui * uj;
            }
        }
    }
    let mut cov_sum = 0.0f32;
    for i in 0..cfg.latent {
        for j in (i + 1)..cfg.latent {
            cov[i][j] /= b;
            cov[j][i] = cov[i][j];
            // 对 (i,j) 与 (j,i) 两个有序项求和。
            cov_sum += 2.0 * cov[i][j] * cov[i][j];
        }
    }
    // 先算对中心化变量 u_k 的梯度，再减去 batch 均值得到对 z_k 的梯度。
    let mut raw = vec![vec![0.0f32; cfg.latent]; traces.len()];
    let mut mean_raw = vec![0.0f32; cfg.latent];
    let scale = 2.0 * cfg.cov_weight / d;
    for (k, trace) in traces.iter().enumerate() {
        for i in 0..cfg.latent {
            let mut acc = 0.0f32;
            for j in 0..cfg.latent {
                if i != j {
                    acc += cov[i][j] * (trace.zs[0][j] - means[j]);
                }
            }
            raw[k][i] = scale * acc / b;
            mean_raw[i] += raw[k][i] / b;
        }
    }
    for (k, trace) in traces.iter_mut().enumerate() {
        for i in 0..cfg.latent {
            trace.grads[0][i] += raw[k][i] - mean_raw[i];
        }
    }
    (var_sum, cov_sum)
}

fn cos_loss_grad(a: &[f32], b: &[f32]) -> (f32, Vec<f32>) {
    let dot: f32 = a.iter().zip(b).map(|(&x, &y)| x * y).sum();
    let na: f32 = a.iter().map(|x| x * x).sum::<f32>().sqrt() + 1e-8;
    let nb: f32 = b.iter().map(|x| x * x).sum::<f32>().sqrt() + 1e-8;
    let cos = dot / (na * nb);
    let grad = a
        .iter()
        .zip(b)
        .map(|(&x, &y)| cos * x / (na * na) - y / (na * nb))
        .collect();
    (cos, grad)
}

fn to_f32(v: &[f64]) -> Vec<f32> {
    v.iter().map(|&x| x as f32).collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::sim::{System, build_dataset};

    #[test]
    fn horizon_one_matches_plain_training() {
        let data = build_dataset(System::Sir);
        let cfg = TrainConfig {
            epochs: 3,
            hidden: 8,
            latent: 4,
            batch_size: 32,
            ..TrainConfig::default_for(data.dim)
        };
        let (mut a, ra) = train_jepa(&data, &cfg);
        let (mut b, rb) = train_jepa_rollout(&data, &cfg, 1, 1.0);
        assert_eq!(ra.steps, rb.steps);
        let s = &data.test[0];
        let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
        let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
        assert!((a.latent_cos(&x, &y) - b.latent_cos(&x, &y)).abs() < 1e-7);
    }

    #[test]
    fn rollout_training_is_finite_and_records_steps() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 4,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            ..TrainConfig::default_for(data.dim)
        };
        let (_, report) = train_jepa_rollout(&data, &cfg, 4, 1.0);
        assert!(report.steps > 0);
        assert!(report.latent_cos.is_finite());
        assert!(report.total_loss.is_finite());
    }

    #[test]
    fn stabilizers_are_finite_with_curriculum_scheduled_sampling_and_cov() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 6,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            cov_weight: 0.5,
            scheduled_sampling: 0.5,
            curriculum: true,
            ..TrainConfig::default_for(data.dim)
        };
        let (_, report) = train_jepa_rollout(&data, &cfg, 8, 2.0);
        assert!(report.steps > 0);
        assert!(report.latent_cos.is_finite());
        assert!(report.var_loss.is_finite());
        assert!(report.total_loss.is_finite());
    }

    #[test]
    fn horizon_weights_decay_and_polynomial_modes() {
        let base_cfg = TrainConfig::default_for(3);
        let mut exp_cfg = base_cfg.clone();
        exp_cfg.horizon_decay = 0.2;
        let exp = horizon_weights(&exp_cfg, 16, 4.0);
        let base = 4.0 / 3.0;
        for &w in &exp[2..=4] {
            assert!((w - base).abs() < 1e-6);
        }
        assert!(exp[8] < exp[4] && exp[16] < exp[8] && exp[16] > 0.0);

        let mut pow_cfg = base_cfg;
        pow_cfg.horizon_power = 1.0;
        let pow = horizon_weights(&pow_cfg, 16, 4.0);
        assert!((pow[8] - base * 0.5).abs() < 1e-6);
        assert!((pow[16] - base * 0.25).abs() < 1e-6);
    }

    #[test]
    fn per_horizon_readout_heads_train_finite() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 4,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            readout_weight: 0.5,
            ..TrainConfig::default_for(data.dim)
        };
        let (_, report) = train_jepa_rollout(&data, &cfg, 8, 2.0);
        assert!(report.steps > 0);
        assert!(report.total_loss.is_finite());
    }

    #[test]
    fn joint_fixed_readout_is_trained_and_saved() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 4,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            fixed_readout_weight: 0.5,
            ..TrainConfig::default_for(data.dim)
        };
        let (model, report) = train_jepa_rollout(&data, &cfg, 4, 2.0);
        assert!(model.joint_readout.is_some());
        assert!(report.total_loss.is_finite());
    }

    #[test]
    fn latent_norm_keeps_unit_norm_and_trains_finite() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 4,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            latent_norm: true,
            ..TrainConfig::default_for(data.dim)
        };
        let (mut model, report) = train_jepa_rollout(&data, &cfg, 4, 2.0);
        assert!(report.total_loss.is_finite());
        let s = &data.test[0];
        let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
        let z = model.encode(&x);
        let n0: f32 = z.iter().map(|v| v * v).sum::<f32>().sqrt();
        let z1 = model.predict(&z);
        let n1: f32 = z1.iter().map(|v| v * v).sum::<f32>().sqrt();
        assert!((n0 - 1.0).abs() < 1e-4, "encode norm={n0}");
        assert!((n1 - 1.0).abs() < 1e-4, "predict norm={n1}");
    }

    #[test]
    fn jump16_predictor_is_saved_and_trains_finite() {
        let data = build_dataset(System::Lorenz);
        let cfg = TrainConfig {
            epochs: 2,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            jump16_weight: 0.5,
            ..TrainConfig::default_for(data.dim)
        };
        let (model, report) = train_jepa_rollout(&data, &cfg, 16, 2.0);
        assert!(model.jump16.is_some());
        assert!(report.total_loss.is_finite());
    }

    #[test]
    fn windows_align_with_rollout_targets() {
        let data = build_dataset(System::Oscillator);
        let windows = build_windows(&data.train, 4);
        let first = &windows[0];
        let s0 = &data.train[0];
        assert_eq!(first.x, to_f32(&s0.x_norm));
        assert_eq!(first.targets[0], to_f32(&s0.y_norm));
        assert_eq!(first.targets[1], to_f32(&data.train[1].y_norm));
    }
}
