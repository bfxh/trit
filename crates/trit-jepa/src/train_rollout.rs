//! Rollout-consistent JEPA 训练：对预测器做 K 步 BPTT，让递归 `g^h(e(x_t))`
//! 直接对齐 EMA 目标编码器给出的未来状态 latent，缓解一步训练后的潜空间分布偏移。

use crate::model::{Jepa, MlpOpt, SplitMix, TrainConfig};
use crate::sim::{Dataset, Sample};
use std::collections::BTreeMap;

use crate::train::{TrainReport, train_jepa};

/// 在数据集 train split 上训练 rollout-consistent JEPA。
///
/// `horizon` 为递归步数 K（<=1 时退回普通一步训练）；`rollout_weight` 是
/// K>=2 步损失相对一步损失的权重，总损失为
/// `(1-cos_1) + weight * mean_{h=2..K} MSE(z_h, tgt_h) + var`。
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
    let windows = build_windows(&dataset.train, horizon);
    let mut model = Jepa::new(dataset.dim, cfg);
    let mut opts = (
        MlpOpt::new(&model.encoder, cfg.lr),
        MlpOpt::new(&model.predictor, cfg.lr),
    );
    let mut rng = SplitMix::new(cfg.seed ^ 0xD1B5_4A32_D192_ED03);
    let mut order: Vec<usize> = (0..windows.len()).collect();
    let batch_size = cfg.batch_size.max(2).min(windows.len());
    let mut last = TrainReport {
        latent_cos: 0.0,
        var_loss: 0.0,
        total_loss: 0.0,
        steps: 0,
    };
    for _epoch in 0..cfg.epochs {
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
                horizon,
                rollout_weight,
                &mut opts,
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
    (model, last)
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
    grads: Vec<Vec<f32>>,
}

fn batch_step(
    model: &mut Jepa,
    windows: &[Window],
    chunk: &[usize],
    cfg: &TrainConfig,
    horizon: usize,
    rollout_weight: f32,
    opts: &mut (MlpOpt, MlpOpt),
) -> (f32, f32, f32) {
    let b = chunk.len() as f32;
    let mut traces: Vec<Trace> = Vec::with_capacity(chunk.len());
    let mut cos1_sum = 0.0f32;
    let mut pred_loss_sum = 0.0f32;
    let multi_weight = rollout_weight / (horizon - 1).max(1) as f32;
    for &idx in chunk {
        let w = &windows[idx];
        let mut zs = Vec::with_capacity(horizon + 1);
        let mut z = model.encoder.forward(&w.x);
        zs.push(z.clone());
        for _ in 0..horizon {
            z = model.predictor.forward(&z);
            zs.push(z.clone());
        }
        let mut grads = vec![Vec::new(); horizon + 1];
        for item in &mut grads {
            *item = vec![0.0f32; cfg.latent];
        }
        for h in 1..=horizon {
            let tgt = model.target.forward(&w.targets[h - 1]);
            let loss_w = if h == 1 { 1.0 } else { multi_weight };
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
            grads,
        });
    }
    let var_sum = add_variance_grad(&mut traces, cfg, b);
    for trace in &mut traces {
        for h in (1..=horizon).rev() {
            let _ = model.predictor.forward(&trace.zs[h - 1]);
            let g_in = model.predictor.backward(&trace.grads[h]);
            for (dst, &src) in trace.grads[h - 1].iter_mut().zip(&g_in) {
                *dst += src;
            }
        }
        model.encoder.forward(&trace.x);
        model.encoder.backward(&trace.grads[0]);
    }
    model.encoder.step(&mut opts.0);
    model.predictor.step(&mut opts.1);
    model.target.ema_from(&model.encoder, cfg.ema_decay);
    let pred_loss = pred_loss_sum / b;
    let var_loss = cfg.var_weight * var_sum / cfg.latent.max(1) as f32;
    (cos1_sum, var_loss * b, (pred_loss + var_loss) * b)
}

fn add_variance_grad(traces: &mut [Trace], cfg: &TrainConfig, b: f32) -> f32 {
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
    var_sum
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
