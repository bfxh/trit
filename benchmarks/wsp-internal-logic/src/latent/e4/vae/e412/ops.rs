//! E4.12 共用算子：softmax / Gumbel / Adam 与对角高斯 KL 的数值和梯度。

use crate::latent::util::next_unit;

pub(super) fn softmax(logits: &[f32]) -> Vec<f32> {
    let max = logits.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    let exps: Vec<f32> = logits.iter().map(|&v| (v - max).exp()).collect();
    let sum: f32 = exps.iter().sum();
    exps.iter().map(|&v| v / sum.max(1e-12)).collect()
}

pub(super) fn categorical_kl(probs: &[f32]) -> f32 {
    let k = probs.len().max(1) as f32;
    probs
        .iter()
        .map(|&p| {
            let p = p.max(1e-12);
            p * (p * k).ln()
        })
        .sum()
}

pub(super) fn argmax(values: &[f32]) -> usize {
    let mut best = (0usize, f32::NEG_INFINITY);
    for (i, &v) in values.iter().enumerate() {
        if v > best.1 {
            best = (i, v);
        }
    }
    best.0
}

pub(super) fn onehot(index: usize, len: usize) -> Vec<f32> {
    let mut out = vec![0.0f32; len];
    out[index.min(len.saturating_sub(1))] = 1.0;
    out
}

pub(super) fn gumbel_softmax(logits: &[f32], rng: &mut u64, tau: f32) -> (Vec<f32>, Vec<f32>) {
    let scaled: Vec<f32> = logits
        .iter()
        .map(|&l| {
            let u = next_unit(rng).clamp(1e-12, 1.0 - 1e-12);
            let g = (-(-u.ln()).ln()) as f32;
            (l + g) / tau
        })
        .collect();
    let soft = softmax(&scaled);
    let hard = onehot(argmax(&soft), logits.len());
    (soft, hard)
}

pub(super) fn sample_categorical(probs: &[f32], seed: &mut u64) -> usize {
    let u = next_unit(seed);
    let mut acc = 0.0f64;
    for (i, &p) in probs.iter().enumerate() {
        acc += f64::from(p.max(0.0));
        if u < acc {
            return i;
        }
    }
    probs.len().saturating_sub(1)
}

pub(super) fn adam_update(
    params: &mut [f32],
    m: &mut [f32],
    v: &mut [f32],
    grad: &[f32],
    step: u32,
) {
    let corr1 = 1.0 - 0.9f32.powi(step as i32);
    let corr2 = 1.0 - 0.999f32.powi(step as i32);
    for i in 0..params.len() {
        let g = grad[i];
        let mi = 0.9 * m[i] + 0.1 * g;
        let vi = 0.999 * v[i] + 0.001 * g * g;
        m[i] = mi;
        v[i] = vi;
        params[i] -= LR * (mi / corr1) / ((vi / corr2).sqrt() + 1e-8);
    }
}

/// 按后验 mode 权重加权各先验分量的对角高斯 KL 及其梯度。
/// `prior_lv` 全 0 时退化为 E4.8–E4.11 的 `residual_kl_dims` 口径。
pub(super) struct KlGrads {
    pub(super) dims: Vec<f32>,
    pub(super) dmu: Vec<f32>,
    pub(super) dlogvar: Vec<f32>,
    pub(super) dprior_m: Vec<f32>,
    pub(super) dprior_lv: Vec<f32>,
}

pub(super) fn residual_kl_grads(
    mu_q: &[f32],
    logvar_q: &[f32],
    probs: &[f32],
    prior_m: &[f32],
    prior_lv: &[f32],
    r_dim: usize,
) -> KlGrads {
    let codes = probs.len();
    let mut dims = vec![0.0f32; r_dim];
    let mut dmu = vec![0.0f32; r_dim];
    let mut dlogvar = vec![0.0f32; r_dim];
    let mut dprior_m = vec![0.0f32; codes * r_dim];
    let mut dprior_lv = vec![0.0f32; codes * r_dim];
    if prior_lv.iter().all(|&lv| lv == 0.0) {
        // 单位方差路径保持与 E4.8–E4.11 相同的累加顺序，确保 CondMode 可逐位对照。
        let mut e1 = vec![0.0f32; r_dim];
        let mut e2 = vec![0.0f32; r_dim];
        for k in 0..codes {
            let p = probs[k];
            for d in 0..r_dim {
                let m = prior_m[k * r_dim + d];
                e1[d] += p * m;
                e2[d] += p * m * m;
            }
        }
        for d in 0..r_dim {
            let vq = logvar_q[d].exp();
            dims[d] =
                0.5 * (mu_q[d] * mu_q[d] - 2.0 * mu_q[d] * e1[d] + e2[d] + vq - 1.0 - logvar_q[d]);
            dmu[d] = mu_q[d] - e1[d];
            dlogvar[d] = 0.5 * (vq - 1.0);
        }
        for k in 0..codes {
            let p = probs[k];
            for d in 0..r_dim {
                let m = prior_m[k * r_dim + d];
                let diff = mu_q[d] - m;
                let vq = logvar_q[d].exp();
                dprior_m[k * r_dim + d] = p * (m - mu_q[d]);
                dprior_lv[k * r_dim + d] = p * 0.5 * (1.0 - vq - diff * diff);
            }
        }
        return KlGrads {
            dims,
            dmu,
            dlogvar,
            dprior_m,
            dprior_lv,
        };
    }
    for k in 0..codes {
        let p = probs[k];
        for d in 0..r_dim {
            let m = prior_m[k * r_dim + d];
            let lv = prior_lv[k * r_dim + d];
            let vp = lv.exp().max(1e-6);
            let vq = logvar_q[d].exp().max(1e-6);
            let diff = mu_q[d] - m;
            let kl = 0.5 * (vq / vp + diff * diff / vp - 1.0 + lv - logvar_q[d]);
            dims[d] += p * kl;
            dmu[d] += p * diff / vp;
            dlogvar[d] += p * 0.5 * (vq / vp - 1.0);
            dprior_m[k * r_dim + d] = p * (m - mu_q[d]) / vp;
            dprior_lv[k * r_dim + d] = p * 0.5 * (1.0 - vq / vp - diff * diff / vp);
        }
    }
    KlGrads {
        dims,
        dmu,
        dlogvar,
        dprior_m,
        dprior_lv,
    }
}

/// E4.8–E4.11 的 unit-variance 残差 KL：保持相同的累加/乘法顺序，供 CondMode/Zero
/// 与 E4.10 dev 逐位对照。
pub(super) fn residual_kl_dims_unit(
    mu: &[f32],
    logvar: &[f32],
    probs: &[f32],
    prior: &[f32],
    r_dim: usize,
) -> (Vec<f32>, Vec<f32>) {
    let codes = probs.len();
    let mut dims = vec![0.0f32; r_dim];
    let mut e1 = vec![0.0f32; r_dim];
    let mut e2 = vec![0.0f32; r_dim];
    for k in 0..codes {
        let p = probs[k];
        for d in 0..r_dim {
            let m = prior[k * r_dim + d];
            e1[d] += p * m;
            e2[d] += p * m * m;
        }
    }
    for d in 0..r_dim {
        let var = (0.5 * logvar[d]).exp();
        dims[d] = 0.5 * (mu[d] * mu[d] - 2.0 * mu[d] * e1[d] + e2[d] + var * var - 1.0 - logvar[d]);
    }
    (dims, e1)
}

/// E4.12 主模块共用常量，避免 `ops` 反向依赖 `e412.rs`。
pub(super) const LR: f32 = 0.004;
