//! 最小 JEPA 训练循环：三值编码器/预测器 + EMA 目标编码器 + 方差防坍塌项。

use crate::model::{Jepa, MlpOpt, SplitMix, TrainConfig};
use crate::sim::Dataset;

/// 训练收尾读数。
#[derive(Clone, Debug)]
pub struct TrainReport {
    /// 最后一轮平均 latent cosine（越大越好）。
    pub latent_cos: f32,
    /// 最后一轮平均方差正则损失。
    pub var_loss: f32,
    /// 最后一轮总损失。
    pub total_loss: f32,
    /// 实际更新步数。
    pub steps: usize,
}

/// 在数据集 train split 上训练最小 JEPA。
#[must_use]
pub fn train_jepa(dataset: &Dataset, cfg: &TrainConfig) -> (Jepa, TrainReport) {
    let mut model = Jepa::new(dataset.dim, cfg);
    let mut enc_opt = MlpOpt::new(&model.encoder, cfg.lr);
    let mut pred_opt = MlpOpt::new(&model.predictor, cfg.lr);
    let pairs: Vec<(Vec<f32>, Vec<f32>)> = dataset
        .train
        .iter()
        .map(|s| (to_f32(&s.x_norm), to_f32(&s.y_norm)))
        .collect();
    let mut rng = SplitMix::new(cfg.seed ^ 0xD1B5_4A32_D192_ED03);
    let mut order: Vec<usize> = (0..pairs.len()).collect();
    let batch_size = cfg.batch_size.max(2).min(pairs.len());
    let mut steps = 0usize;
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
            let (cos_sum, var_sum, loss_sum) =
                batch_step(&mut model, &pairs, chunk, cfg, &mut enc_opt, &mut pred_opt);
            steps += 1;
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
    last.steps = steps;
    (model, last)
}

fn batch_step(
    model: &mut Jepa,
    pairs: &[(Vec<f32>, Vec<f32>)],
    chunk: &[usize],
    cfg: &TrainConfig,
    enc_opt: &mut MlpOpt,
    pred_opt: &mut MlpOpt,
) -> (f32, f32, f32) {
    let b = chunk.len() as f32;
    let mut zs: Vec<Vec<f32>> = Vec::with_capacity(chunk.len());
    let mut grad_zs: Vec<Vec<f32>> = Vec::with_capacity(chunk.len());
    let mut cos_sum = 0.0f32;
    // 逐样本前向/反向预测器；先不回传 encoder，等方差梯度一起回传。
    for &idx in chunk {
        let (x, y) = &pairs[idx];
        let z = model.encoder.forward(x);
        let z_hat = model.predictor.forward(&z);
        let z_tgt = model.target.forward(y);
        let (cos, g_hat) = cos_loss_grad(&z_hat, &z_tgt);
        cos_sum += cos;
        let g_hat_scaled: Vec<f32> = g_hat.iter().map(|&g| g / b).collect();
        let g_z = model.predictor.backward(&g_hat_scaled);
        zs.push(z);
        grad_zs.push(g_z);
    }
    let d = cfg.latent.max(1) as f32;
    let mut var_sum = 0.0f32;
    let mut means = vec![0.0f32; cfg.latent];
    for z in &zs {
        for j in 0..cfg.latent {
            means[j] += z[j];
        }
    }
    for m in &mut means {
        *m /= b;
    }
    let mut stds = vec![0.0f32; cfg.latent];
    for z in &zs {
        for j in 0..cfg.latent {
            let diff = z[j] - means[j];
            stds[j] += diff * diff;
        }
    }
    for j in 0..cfg.latent {
        stds[j] = (stds[j] / b).sqrt().max(1e-4);
        let gap = cfg.var_margin - stds[j];
        if gap > 0.0 {
            let l = gap * gap;
            var_sum += l;
            let coef = -2.0 * cfg.var_weight / d * gap / (b * stds[j]);
            for (bi, z) in zs.iter().enumerate() {
                grad_zs[bi][j] += coef * (z[j] - means[j]);
            }
        }
    }
    // 回传 encoder（重新 forward 以恢复该样本缓存）。
    for (bi, &idx) in chunk.iter().enumerate() {
        let (x, _) = &pairs[idx];
        model.encoder.forward(x);
        model.encoder.backward(&grad_zs[bi]);
    }
    model.encoder.step(enc_opt);
    model.predictor.step(pred_opt);
    model.target.ema_from(&model.encoder, cfg.ema_decay);
    let pred_loss = b - cos_sum;
    let var_loss = cfg.var_weight * var_sum / d;
    (cos_sum, var_loss, pred_loss + var_loss)
}

/// 返回 `(cos, ∂(1-cos)/∂a)`（未除 batch）。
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
    fn cos_loss_grad_matches_finite_difference() {
        let a = [0.3f32, -0.7, 0.2];
        let b = [0.5f32, 0.1, -0.4];
        let (_, grad) = cos_loss_grad(&a, &b);
        let h = 1e-4;
        for i in 0..3 {
            let mut ap = a;
            let mut am = a;
            ap[i] += h;
            am[i] -= h;
            let (cp, _) = cos_loss_grad(&ap, &b);
            let (cm, _) = cos_loss_grad(&am, &b);
            let numeric = ((1.0 - cp) - (1.0 - cm)) / (2.0 * h);
            assert!(
                (grad[i] - numeric).abs() < 1e-3,
                "i={i} g={} n={numeric}",
                grad[i]
            );
        }
    }

    #[test]
    fn small_training_run_reduces_cosine_loss() {
        let data = build_dataset(System::Sir);
        let cfg = TrainConfig {
            epochs: 12,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            lr: 0.01,
            ..TrainConfig::default_for(data.dim)
        };
        let (mut model, report) = train_jepa(&data, &cfg);
        assert!(report.steps > 0);
        let mut cos_sum = 0.0f32;
        for s in &data.test {
            let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
            let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
            cos_sum += model.latent_cos(&x, &y);
        }
        let mean_cos = cos_sum / data.test.len() as f32;
        assert!(mean_cos > 0.5, "测试集平均 latent cos 太低: {mean_cos}");
    }
}
