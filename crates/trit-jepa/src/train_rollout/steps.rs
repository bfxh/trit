//! rollout 训练步骤辅助（拆分子模块）。

use super::*;

mod helpers;
pub(crate) use helpers::*;

/// 课程学习阶段 horizon：K>=16 时走 4→8→16（50%/25%/25% epochs），
/// K>=8 时走 4→8（65%/35% epochs），否则恒定。短阶段会重建对应窗口，
/// 避免因为最大窗口数不足而少看训练起点。
pub(crate) fn stage_horizon(epoch: usize, epochs: usize, max_horizon: usize) -> usize {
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

pub(crate) struct Window {
    pub(crate) x: Vec<f32>,
    pub(crate) targets: Vec<Vec<f32>>,
}

pub(crate) fn build_windows(train: &[Sample], horizon: usize) -> Vec<Window> {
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

pub(crate) struct Trace {
    pub(crate) x: Vec<f32>,
    zs: Vec<Vec<f32>>,
    pub(crate) states: Vec<Vec<f32>>,
    pred_inputs: Vec<Vec<f32>>,
    pred_cuts: Vec<bool>,
    pub(crate) grads: Vec<Vec<f32>>,
}

/// 训练独立 `target_h` 步跳跃预测器：主 JEPA 训练结束后，固定 encoder/target，
/// 预测 `target_latent(x_{t+target_h})`（stop-gradient），不干扰主 predictor。
/// 可额外对齐 target 空间固定一步读出与主 rollout 一步读出。
#[allow(clippy::too_many_arguments)]
pub(crate) fn train_jump_target(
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
pub(crate) fn add_readout_grad(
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
pub(crate) fn main_rollout_pairs(
    model: &mut Jepa,
    samples: &[Sample],
) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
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
pub(crate) fn target_latent_pairs(
    model: &mut Jepa,
    samples: &[Sample],
) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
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
pub(crate) fn horizon_weights(cfg: &TrainConfig, horizon: usize, rollout_weight: f32) -> Vec<f32> {
    let mut weights = vec![0.0f32; horizon + 1];
    if cfg.rollout.horizon_power > 0.0 || cfg.rollout.horizon_decay > 0.0 {
        // 保持 K=4 时每步 weight/3 的短 horizon 权重；h>4 衰减。
        let base = rollout_weight / 3.0;
        for (h, slot) in weights.iter_mut().enumerate().take(horizon + 1).skip(2) {
            *slot = if h <= 4 {
                base
            } else if cfg.rollout.horizon_power > 0.0 {
                base * (4.0 / h as f32).powf(cfg.rollout.horizon_power)
            } else {
                base * cfg.rollout.horizon_decay.powi(h as i32 - 4)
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
pub(crate) fn batch_step(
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
        let scale = cfg.readout.readout_weight / (b * hf);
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
                readout_loss_sum += cfg.readout.readout_weight * mse / (b * hf);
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
                let weight =
                    cfg.readout.fixed_readout_weight * if h >= 16 { h16_scale } else { 1.0 };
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
        let scale = cfg.readout.h16_readout_weight / b;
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
            h16_loss_sum += cfg.readout.h16_readout_weight * mse / b;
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
    model.target.ema_from(&model.encoder, cfg.rollout.ema_decay);
    let pred_loss = pred_loss_sum / b;
    let d = cfg.latent.max(1) as f32;
    let var_loss = (cfg.var_weight * var_sum + cfg.rollout.cov_weight * cov_sum) / d;
    (
        cos1_sum,
        var_loss * b,
        (pred_loss + var_loss + readout_loss_sum + fixed_loss_sum + h16_loss_sum) * b,
    )
}

/// 对 batch 的 encoder latent（z0）加方差下界惩罚 + VICReg 协方差去相关惩罚。
/// 返回 `(variance_penalty, off_diagonal_covariance_penalty)`。
pub(crate) fn add_variance_cov_grad(traces: &mut [Trace], cfg: &TrainConfig, b: f32) -> (f32, f32) {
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
        let gap = cfg.rollout.var_margin - stds[j];
        if gap > 0.0 {
            var_sum += gap * gap;
            let coef = -2.0 * cfg.var_weight / d * gap / (b * stds[j]);
            for trace in traces.iter_mut() {
                trace.grads[0][j] += coef * (trace.zs[0][j] - means[j]);
            }
        }
    }
    if cfg.rollout.cov_weight <= 0.0 || cfg.latent < 2 {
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
    let scale = 2.0 * cfg.rollout.cov_weight / d;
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
