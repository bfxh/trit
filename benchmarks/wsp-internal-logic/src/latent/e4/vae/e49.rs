//! E4.9：先验缺口全面修复：分离式 per-mode 解码器 + mode 位自监督 + 条件先验 + 去噪。
//!
//! 针对 E4.8 诊断的瓶颈：(1) 共享 tanh 解码器让残差承担模式变换，导致先验失配；
//! (2) 均匀 mode 码/解码覆盖不足；(3) 强 KL 靠坍缩换 prior。修复为：每 mode 码独立
//! 仿射头 `W_k c + b_k`，残差只走零初始化加性 logit 通道 `U r`；用可见输出的 mode
//! 3 位做离散码自监督（无额外标签）；条件-模式线性先验均值 `m(c,mode)`；训练时用
//! 先验残差样本做解码器去噪辅助损失。固定 800 轮，7 配置 × 16 模型，保留 `sep-r0`
//! 纯离散与无 aux / 无 denoise / 无先验均值对照，检验 recon/swap/probe/prior 同时高。

use super::data::{
    BITS, CONDITIONS, FOLDS, MODES, OUTPUTS, SEEDS, code_of_logits, condition, target,
    target_codes, train_conditions,
};
use super::net::{Dense, HIDDEN, bce_grad, exact_logits, normal_vec};
use crate::latent::util::next_unit;

const EPOCHS: usize = 800;
const LR: f32 = 0.004;
const KL_WARMUP: usize = 150;
const SAMPLE_DRAWS: usize = 4;
const PRIOR_SAMPLES: usize = 64;
const PRIOR_DRAWS: usize = 8;
const ACTIVE_KL: f64 = 0.01;
const T_CRIT_DF15: f64 = 2.131;
const LOGVAR_MIN: f32 = -6.0;
const LOGVAR_MAX: f32 = 2.0;
const MODE_TAU: f32 = 1.0;
const MSG: usize = OUTPUTS * (BITS + 1);

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum PriorKind {
    Zero,
    Mode,
    CondMode,
}

#[derive(Clone, Copy)]
struct Config {
    name: &'static str,
    residual: usize,
    prior: PriorKind,
    denoise: f32,
    bits_aux: f32,
}

const CONFIGS: &[Config] = &[
    Config { name: "sep-r0-bits", residual: 0, prior: PriorKind::Zero, denoise: 0.0, bits_aux: 1.5 },
    Config { name: "sep-r4-p0", residual: 4, prior: PriorKind::Zero, denoise: 0.0, bits_aux: 0.0 },
    Config { name: "sep-r4-p0-bits", residual: 4, prior: PriorKind::Zero, denoise: 0.0, bits_aux: 1.5 },
    Config { name: "sep-r4-p0-bits-dn", residual: 4, prior: PriorKind::Zero, denoise: 1.0, bits_aux: 1.5 },
    Config { name: "sep-r4-pm-bits-dn", residual: 4, prior: PriorKind::Mode, denoise: 1.0, bits_aux: 1.5 },
    Config { name: "sep-r4-cp-bits", residual: 4, prior: PriorKind::CondMode, denoise: 0.0, bits_aux: 1.5 },
    Config { name: "sep-r4-cp-bits-dn", residual: 4, prior: PriorKind::CondMode, denoise: 1.0, bits_aux: 1.5 },
];

fn softmax(logits: &[f32]) -> Vec<f32> {
    let max = logits.iter().copied().fold(f32::NEG_INFINITY, f32::max);
    let exps: Vec<f32> = logits.iter().map(|&v| (v - max).exp()).collect();
    let sum: f32 = exps.iter().sum();
    exps.iter().map(|&v| v / sum.max(1e-12)).collect()
}

fn categorical_kl(probs: &[f32]) -> f32 {
    let k = probs.len().max(1) as f32;
    probs
        .iter()
        .map(|&p| {
            let p = p.max(1e-12);
            p * (p * k).ln()
        })
        .sum()
}

fn argmax(values: &[f32]) -> usize {
    let mut best = (0usize, f32::NEG_INFINITY);
    for (i, &v) in values.iter().enumerate() {
        if v > best.1 {
            best = (i, v);
        }
    }
    best.0
}

fn onehot(index: usize, len: usize) -> Vec<f32> {
    let mut out = vec![0.0f32; len];
    out[index.min(len.saturating_sub(1))] = 1.0;
    out
}

fn gumbel_softmax(logits: &[f32], rng: &mut u64, tau: f32) -> (Vec<f32>, Vec<f32>) {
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

fn sample_categorical(probs: &[f32], seed: &mut u64) -> usize {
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

fn residual_kl_dims(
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
        dims[d] = 0.5
            * (mu[d] * mu[d] - 2.0 * mu[d] * e1[d] + e2[d] + var * var - 1.0 - logvar[d]);
    }
    (dims, e1)
}

fn adam_update(params: &mut [f32], m: &mut [f32], v: &mut [f32], grad: &[f32], step: u32) {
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

struct Encoded {
    hidden: Vec<f32>,
    mode_logits: Vec<f32>,
    mode_probs: Vec<f32>,
    mu_r: Vec<f32>,
    raw_logvar_r: Vec<f32>,
    logvar_r: Vec<f32>,
    sigma_r: Vec<f32>,
}

struct Model {
    cfg: Config,
    enc1: Dense,
    mode_head: Dense,
    res_head: Option<Dense>,
    mode_w: Vec<f32>,
    mode_m: Vec<f32>,
    mode_v: Vec<f32>,
    res_w: Vec<f32>,
    res_m: Vec<f32>,
    res_v: Vec<f32>,
    prior_params: Vec<f32>,
    prior_m: Vec<f32>,
    prior_v: Vec<f32>,
    bits_w: Vec<f32>,
    bits_m: Vec<f32>,
    bits_v: Vec<f32>,
    step: u32,
    rng: u64,
}

impl Model {
    fn new(cfg: Config, seed: u64) -> Self {
        let r = cfg.residual;
        let prior_len = match cfg.prior {
            PriorKind::Zero => 0,
            PriorKind::Mode => MODES * r,
            PriorKind::CondMode => MODES * r * (BITS + 1),
        };
        let mut mode_w = vec![0.0f32; MODES * MSG];
        let mut bits_w = vec![0.0f32; MODES * 3];
        let mut init_rng = seed ^ 0xE4A9_1111;
        if !mode_w.is_empty() {
            normal_vec(&mut init_rng, &mut mode_w);
            for v in &mut mode_w {
                *v *= 0.05;
            }
            normal_vec(&mut init_rng, &mut bits_w);
            for v in &mut bits_w {
                *v *= 0.05;
            }
        }
        Self {
            cfg,
            enc1: Dense::new(HIDDEN, BITS + OUTPUTS, seed ^ 0xE4A9_1001),
            mode_head: Dense::new(MODES, HIDDEN, seed ^ 0xE4A9_2002),
            res_head: (r > 0).then(|| Dense::new(2 * r, HIDDEN, seed ^ 0xE4A9_2A2A)),
            mode_w,
            mode_m: vec![0.0f32; MODES * MSG],
            mode_v: vec![0.0f32; MODES * MSG],
            res_w: vec![0.0f32; OUTPUTS * r],
            res_m: vec![0.0f32; OUTPUTS * r],
            res_v: vec![0.0f32; OUTPUTS * r],
            prior_params: vec![0.0f32; prior_len],
            prior_m: vec![0.0f32; prior_len],
            prior_v: vec![0.0f32; prior_len],
            bits_w,
            bits_m: vec![0.0f32; MODES * 3],
            bits_v: vec![0.0f32; MODES * 3],
            step: 0,
            rng: seed ^ 0xE4A9_5A5A,
        }
    }

    fn posterior(&self, c: &[f32], y: &[f32]) -> Encoded {
        let mut input = Vec::with_capacity(BITS + OUTPUTS);
        input.extend_from_slice(c);
        input.extend_from_slice(y);
        let hidden: Vec<f32> = self.enc1.forward(&input).iter().map(|v| v.tanh()).collect();
        let mode_logits = self.mode_head.forward(&hidden);
        let mode_probs = softmax(&mode_logits);
        let (mu_r, raw_logvar_r, logvar_r, sigma_r) = if let Some(head) = &self.res_head {
            let p = head.forward(&hidden);
            let r = self.cfg.residual;
            let mu = p[..r].to_vec();
            let raw = p[r..].to_vec();
            let logvar: Vec<f32> = raw.iter().map(|&v| v.clamp(LOGVAR_MIN, LOGVAR_MAX)).collect();
            let sigma: Vec<f32> = logvar.iter().map(|&v| (0.5 * v).exp()).collect();
            (mu, raw, logvar, sigma)
        } else {
            (Vec::new(), Vec::new(), Vec::new(), Vec::new())
        };
        Encoded { hidden, mode_logits, mode_probs, mu_r, raw_logvar_r, logvar_r, sigma_r }
    }

    fn prior_mean_for(&self, c: &[f32], mode: usize) -> Vec<f32> {
        let r = self.cfg.residual;
        if r == 0 {
            return Vec::new();
        }
        match self.cfg.prior {
            PriorKind::Zero => vec![0.0f32; r],
            PriorKind::Mode => self.prior_params[mode * r..(mode + 1) * r].to_vec(),
            PriorKind::CondMode => {
                let stride = r * (BITS + 1);
                let off = mode * stride;
                let mut out = vec![0.0f32; r];
                for (d, value) in out.iter_mut().enumerate() {
                    let base = off + d * (BITS + 1);
                    let mut sum = self.prior_params[base];
                    for j in 0..BITS {
                        sum += self.prior_params[base + 1 + j] * c[j];
                    }
                    *value = sum;
                }
                out
            }
        }
    }

    fn prior_values(&self, c: &[f32]) -> Vec<f32> {
        let r = self.cfg.residual;
        let mut out = vec![0.0f32; MODES * r];
        if r == 0 {
            return out;
        }
        for k in 0..MODES {
            let m = self.prior_mean_for(c, k);
            out[k * r..(k + 1) * r].copy_from_slice(&m);
        }
        out
    }

    fn decode_logits(&self, c: &[f32], mode: usize, r: &[f32]) -> Vec<f32> {
        let off = mode * MSG;
        let r_dim = self.cfg.residual;
        let mut logits = vec![0.0f32; OUTPUTS];
        for (out, logit) in logits.iter_mut().enumerate() {
            let b = off + out * (BITS + 1);
            let mut sum = self.mode_w[b];
            for j in 0..BITS {
                sum += self.mode_w[b + 1 + j] * c[j];
            }
            for d in 0..r_dim {
                sum += self.res_w[out * r_dim + d] * r[d];
            }
            *logit = sum;
        }
        logits
    }

    fn decode_posterior_mean(&self, c: &[f32], p: &Encoded) -> Vec<f32> {
        self.decode_logits(c, argmax(&p.mode_probs), &p.mu_r)
    }

    fn sample_latent(&self, p: &Encoded, seed: &mut u64) -> (usize, Vec<f32>) {
        let mode = sample_categorical(&p.mode_probs, seed);
        let mut eps = vec![0.0f32; self.cfg.residual];
        if !eps.is_empty() {
            normal_vec(seed, &mut eps);
        }
        let r: Vec<f32> = p
            .mu_r
            .iter()
            .zip(&p.sigma_r)
            .zip(&eps)
            .map(|((&m, &s), &e)| m + s * e)
            .collect();
        (mode, r)
    }

    fn train(&mut self, fold: usize, shuffle_seed: u64) {
        let conds = train_conditions(fold);
        let samples: Vec<(usize, usize)> = conds
            .iter()
            .flat_map(|&c| (0..MODES).map(move |m| (c, m)))
            .collect();
        let mut order: Vec<usize> = (0..samples.len()).collect();
        let mut shuffle = shuffle_seed ^ 0xE4A9_5EED;
        for epoch in 0..EPOCHS {
            let beta = ((epoch + 1) as f32 / KL_WARMUP as f32).min(1.0);
            for i in (1..order.len()).rev() {
                let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
                order.swap(i, j);
            }
            for &idx in &order {
                let (c_index, mode) = samples[idx];
                let c = condition(c_index);
                let y = target(c_index, mode);
                self.train_step(&c, &y, beta);
            }
        }
    }

    fn update_prior(
        &mut self,
        c: &[f32],
        probs: &[f32],
        mu: &[f32],
        prior_pair: &[f32],
        beta_res: f32,
        step: u32,
    ) {
        let r = self.cfg.residual;
        if r == 0 || self.cfg.prior == PriorKind::Zero {
            return;
        }
        let mut grad = vec![0.0f32; self.prior_params.len()];
        for k in 0..MODES {
            for d in 0..r {
                let m = prior_pair[k * r + d];
                let gm = beta_res * probs[k] * (m - mu[d]);
                match self.cfg.prior {
                    PriorKind::Zero => {}
                    PriorKind::Mode => grad[k * r + d] += gm,
                    PriorKind::CondMode => {
                        let base = k * r * (BITS + 1) + d * (BITS + 1);
                        grad[base] += gm;
                        for j in 0..BITS {
                            grad[base + 1 + j] += gm * c[j];
                        }
                    }
                }
            }
        }
        adam_update(
            &mut self.prior_params,
            &mut self.prior_m,
            &mut self.prior_v,
            &grad,
            step,
        );
    }

    fn train_step(&mut self, c: &[f32], y: &[f32], beta: f32) {
        let enc = self.posterior(c, y);
        let (soft, hard) = gumbel_softmax(&enc.mode_logits, &mut self.rng, MODE_TAU);
        let _ = hard;
        let hard_idx = argmax(&soft);
        let r_dim = self.cfg.residual;
        let mut eps = vec![0.0f32; r_dim];
        if r_dim > 0 {
            normal_vec(&mut self.rng, &mut eps);
        }
        let r: Vec<f32> = enc
            .mu_r
            .iter()
            .zip(&enc.sigma_r)
            .zip(&eps)
            .map(|((&m, &s), &e)| m + s * e)
            .collect();
        let mut base_all = Vec::with_capacity(MODES * OUTPUTS);
        for k in 0..MODES {
            let off = k * MSG;
            for out in 0..OUTPUTS {
                let b = off + out * (BITS + 1);
                let mut sum = self.mode_w[b];
                for j in 0..BITS {
                    sum += self.mode_w[b + 1 + j] * c[j];
                }
                base_all.push(sum);
            }
        }
        let mut logits = base_all[hard_idx * OUTPUTS..(hard_idx + 1) * OUTPUTS].to_vec();
        for out in 0..OUTPUTS {
            for d in 0..r_dim {
                logits[out] += self.res_w[out * r_dim + d] * r[d];
            }
        }
        self.step += 1;
        let step = self.step;
        let dlogits = bce_grad(&logits, y);
        let mut g_mode = vec![0.0f32; MSG];
        for out in 0..OUTPUTS {
            g_mode[out * (BITS + 1)] = dlogits[out];
            for j in 0..BITS {
                g_mode[out * (BITS + 1) + 1 + j] = dlogits[out] * c[j];
            }
        }
        let mut g_res = vec![0.0f32; OUTPUTS * r_dim];
        for out in 0..OUTPUTS {
            for d in 0..r_dim {
                g_res[out * r_dim + d] = dlogits[out] * r[d];
            }
        }
        let mut extra_denoise: Option<(usize, Vec<f32>)> = None;
        if self.cfg.denoise > 0.0 && r_dim > 0 {
            let kd = argmax(&enc.mode_probs);
            let pm = self.prior_mean_for(c, kd);
            let mut eps2 = vec![0.0f32; r_dim];
            normal_vec(&mut self.rng, &mut eps2);
            let rp: Vec<f32> = pm.iter().zip(&eps2).map(|(a, b)| a + b).collect();
            let mut logp = base_all[kd * OUTPUTS..(kd + 1) * OUTPUTS].to_vec();
            for out in 0..OUTPUTS {
                for d in 0..r_dim {
                    logp[out] += self.res_w[out * r_dim + d] * rp[d];
                }
            }
            let alpha = self.cfg.denoise;
            let dp = bce_grad(&logp, y);
            let mut gd = vec![0.0f32; MSG];
            for out in 0..OUTPUTS {
                gd[out * (BITS + 1)] = alpha * dp[out];
                for j in 0..BITS {
                    gd[out * (BITS + 1) + 1 + j] = alpha * dp[out] * c[j];
                }
                for d in 0..r_dim {
                    g_res[out * r_dim + d] += alpha * dp[out] * rp[d];
                }
            }
            if kd == hard_idx {
                for i in 0..MSG {
                    g_mode[i] += gd[i];
                }
            } else {
                extra_denoise = Some((kd, gd));
            }
        }

        let mut dz_bits = vec![0.0f32; MODES];
        let mut g_bits = vec![0.0f32; MODES * 3];
        if self.cfg.bits_aux > 0.0 {
            let y_bits = &y[BITS..];
            let boff = hard_idx * 3;
            let bits: Vec<f32> = self.bits_w[boff..boff + 3].to_vec();
            let db = bce_grad(&bits, y_bits);
            let alpha = self.cfg.bits_aux;
            for b in 0..3 {
                g_bits[boff + b] = alpha * db[b];
            }
            for k in 0..MODES {
                dz_bits[k] = alpha
                    * (0..3)
                        .map(|b| db[b] * self.bits_w[k * 3 + b])
                        .sum::<f32>();
            }
            adam_update(&mut self.bits_w, &mut self.bits_m, &mut self.bits_v, &g_bits, step);
        }
        let off = hard_idx * MSG;
        let mut sel_mode = vec![0.0f32; MSG];
        let mut sel_m = vec![0.0f32; MSG];
        let mut sel_v = vec![0.0f32; MSG];
        sel_mode.copy_from_slice(&self.mode_w[off..off + MSG]);
        sel_m.copy_from_slice(&self.mode_m[off..off + MSG]);
        sel_v.copy_from_slice(&self.mode_v[off..off + MSG]);
        adam_update(&mut sel_mode, &mut sel_m, &mut sel_v, &g_mode, step);
        self.mode_w[off..off + MSG].copy_from_slice(&sel_mode);
        self.mode_m[off..off + MSG].copy_from_slice(&sel_m);
        self.mode_v[off..off + MSG].copy_from_slice(&sel_v);
        if let Some((kd, gd)) = extra_denoise {
            let off2 = kd * MSG;
            let mut w2 = vec![0.0f32; MSG];
            let mut m2 = vec![0.0f32; MSG];
            let mut v2 = vec![0.0f32; MSG];
            w2.copy_from_slice(&self.mode_w[off2..off2 + MSG]);
            m2.copy_from_slice(&self.mode_m[off2..off2 + MSG]);
            v2.copy_from_slice(&self.mode_v[off2..off2 + MSG]);
            adam_update(&mut w2, &mut m2, &mut v2, &gd, step);
            self.mode_w[off2..off2 + MSG].copy_from_slice(&w2);
            self.mode_m[off2..off2 + MSG].copy_from_slice(&m2);
            self.mode_v[off2..off2 + MSG].copy_from_slice(&v2);
        }
        if r_dim > 0 {
            adam_update(&mut self.res_w, &mut self.res_m, &mut self.res_v, &g_res, step);
        }

        let codes = MODES;
        let mut dz_soft = vec![0.0f32; codes];
        for k in 0..codes {
            dz_soft[k] = (0..OUTPUTS)
                .map(|out| dlogits[out] * base_all[k * OUTPUTS + out])
                .sum::<f32>()
                + dz_bits[k];
        }
        let dot: f32 = soft.iter().zip(&dz_soft).map(|(p, g)| p * g).sum();
        let kl_mode = categorical_kl(&enc.mode_probs);
        let mut dl_mode = vec![0.0f32; codes];
        for k in 0..codes {
            let st = soft[k] * (dz_soft[k] - dot) / MODE_TAU;
            let p = enc.mode_probs[k].max(1e-12);
            let kl_grad = enc.mode_probs[k] * ((p * codes as f32).ln() - kl_mode);
            dl_mode[k] = st + beta * kl_grad;
        }
        let mut d_hidden = self.mode_head.backward(&enc.hidden, &dl_mode, LR, step);

        if self.res_head.is_some() {
            let beta_res = beta;
            let prior_pair = self.prior_values(c);
            let (kl_dims, e1) =
                residual_kl_dims(&enc.mu_r, &enc.logvar_r, &enc.mode_probs, &prior_pair, r_dim);
            let _ = kl_dims;
            let mut dmu = vec![0.0f32; r_dim];
            let mut dlogvar = vec![0.0f32; r_dim];
            for d in 0..r_dim {
                let mut g = 0.0f32;
                for out in 0..OUTPUTS {
                    g += dlogits[out] * self.res_w[out * r_dim + d];
                }
                dmu[d] = g + beta_res * (enc.mu_r[d] - e1[d]);
                let kl_v = beta_res * 0.5 * (enc.sigma_r[d] * enc.sigma_r[d] - 1.0);
                let mut dlv = g * eps[d] * 0.5 * enc.sigma_r[d] + kl_v;
                let raw = enc.raw_logvar_r[d];
                if raw <= LOGVAR_MIN || raw >= LOGVAR_MAX {
                    dlv = 0.0;
                }
                dlogvar[d] = dlv;
            }
            self.update_prior(c, &enc.mode_probs, &enc.mu_r, &prior_pair, beta_res, step);
            let mut dparams_r = Vec::with_capacity(2 * r_dim);
            dparams_r.extend_from_slice(&dmu);
            dparams_r.extend_from_slice(&dlogvar);
            if let Some(head) = &mut self.res_head {
                let dhr = head.backward(&enc.hidden, &dparams_r, LR, step);
                for i in 0..d_hidden.len() {
                    d_hidden[i] += dhr[i];
                }
            }
        }
        let dpre: Vec<f32> = d_hidden
            .iter()
            .zip(&enc.hidden)
            .map(|(g, h)| g * (1.0 - h * h))
            .collect();
        let mut input = Vec::with_capacity(BITS + OUTPUTS);
        input.extend_from_slice(c);
        input.extend_from_slice(y);
        let _ = self.enc1.backward(&input, &dpre, LR, step);
    }
}

mod eval;
use eval::{Metrics, evaluate};

fn mean(xs: &[f64]) -> f64 {
    xs.iter().sum::<f64>() / xs.len().max(1) as f64
}

fn ci95(xs: &[f64]) -> (f64, f64, f64) {
    let m = mean(xs);
    if xs.len() < 2 {
        return (m, m, m);
    }
    let var = xs.iter().map(|x| (x - m).powi(2)).sum::<f64>() / (xs.len() - 1) as f64;
    let half = T_CRIT_DF15 * (var / xs.len() as f64).sqrt();
    (m, m - half, m + half)
}

fn field_mean(rows: &[Metrics], f: fn(&Metrics) -> f64) -> f64 {
    mean(&rows.iter().map(f).collect::<Vec<_>>())
}

fn field_ci(rows: &[Metrics], f: fn(&Metrics) -> f64) -> String {
    let (m, lo, hi) = ci95(&rows.iter().map(f).collect::<Vec<_>>());
    format!("{m:.3} [{lo:.3},{hi:.3}]")
}

fn delta_ci(candidate: &[Metrics], base: &[Metrics], f: fn(&Metrics) -> f64) -> String {
    let diffs: Vec<f64> = candidate.iter().zip(base).map(|(a, b)| f(a) - f(b)).collect();
    let (m, lo, hi) = ci95(&diffs);
    format!("{m:+.3} [{lo:+.3},{hi:+.3}]")
}

pub(super) fn run() {
    let total = FOLDS.len() * SEEDS;
    println!(
        "E4.9 prior-gap repair: separated per-mode decoder + conditional prior + denoise (16 conditions x 8 modes x {OUTPUTS} bits, 4 folds x {SEEDS} seeds = {total} models/variant; 95% model t-CI)"
    );
    let mut all: Vec<(&'static str, Vec<Metrics>)> = Vec::new();
    for &cfg in CONFIGS {
        let mut rows = Vec::with_capacity(total);
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let model_seed = 0xE4A9_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 4099 + 37);
                let mut model = Model::new(cfg, model_seed);
                model.train(fold, model_seed ^ 0xE4A9_0F01);
                rows.push(evaluate(&model, fold, model_seed));
            }
        }
        println!(
            "  {}: residual={} prior={:?} denoise={:.1} bits_aux={:.1} recon_held={:.3} sample_held={:.3} swap_held={:.3} probe_held={:.3} prior_valid={:.3} prior_modes={:.2}/8 code_prior_res={:.3} code_prior_cond={:.3} uniform_resmean={:.3} uniform_resmean_cond={:.3} codes_used={:.1}/8 kl={:.3} kl_mode={:.3} kl_res={:.3} active_res={:.2}/{} sigma_res={:.3} res_gain={:.3}",
            cfg.name, cfg.residual, cfg.prior, cfg.denoise, cfg.bits_aux,
            field_mean(&rows, |m| m.recon_held),
            field_mean(&rows, |m| m.sample_held),
            field_mean(&rows, |m| m.swap_held),
            field_mean(&rows, |m| m.probe_held),
            field_mean(&rows, |m| m.prior_valid),
            field_mean(&rows, |m| m.prior_modes),
            field_mean(&rows, |m| m.code_prior_res),
            field_mean(&rows, |m| m.code_prior_cond),
            field_mean(&rows, |m| m.uniform_resmean),
            field_mean(&rows, |m| m.uniform_resmean_cond),
            field_mean(&rows, |m| m.codes_used),
            field_mean(&rows, |m| m.kl),
            field_mean(&rows, |m| m.kl_mode),
            field_mean(&rows, |m| m.kl_res),
            field_mean(&rows, |m| m.active_res),
            cfg.residual,
            field_mean(&rows, |m| m.sigma_res),
            field_mean(&rows, |m| m.res_gain),
        );
        println!(
            "    {} ci95: recon_held={} sample_held={} swap_held={} prior_valid={} code_prior_cond={} uniform_resmean_cond={}",
            cfg.name,
            field_ci(&rows, |m| m.recon_held),
            field_ci(&rows, |m| m.sample_held),
            field_ci(&rows, |m| m.swap_held),
            field_ci(&rows, |m| m.prior_valid),
            field_ci(&rows, |m| m.code_prior_cond),
            field_ci(&rows, |m| m.uniform_resmean_cond),
        );
        all.push((cfg.name, rows));
    }
    let base = all
        .iter()
        .find(|(name, _)| *name == "sep-r4-p0")
        .map(|(_, rows)| rows.clone())
        .expect("sep-r4-p0 reference");
    for (name, rows) in &all {
        if *name == "sep-r4-p0" {
            continue;
        }
        println!(
            "    delta_vs_sep_p0 {name}: recon_held={} sample_held={} swap_held={} prior_valid={} code_prior_cond={}",
            delta_ci(rows, &base, |m| m.recon_held),
            delta_ci(rows, &base, |m| m.sample_held),
            delta_ci(rows, &base, |m| m.swap_held),
            delta_ci(rows, &base, |m| m.prior_valid),
            delta_ci(rows, &base, |m| m.code_prior_cond),
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn separated_heads_are_independent() {
        let cfg = Config { name: "test", residual: 0, prior: PriorKind::Zero, denoise: 0.0, bits_aux: 0.0 };
        let mut model = Model::new(cfg, 9);
        model.mode_w.fill(0.0);
        let c = condition(3);
        let zero = model.decode_logits(&c, 2, &[]);
        assert!(zero.iter().all(|v| *v == 0.0));
        model.mode_w[2 * MSG] = 1.25;
        let changed = model.decode_logits(&c, 2, &[]);
        assert!((changed[0] - 1.25).abs() < 1e-6);
        assert!(model.decode_logits(&c, 1, &[]).iter().all(|v| *v == 0.0));
    }

    #[test]
    fn condition_mode_prior_is_affine_in_c() {
        let cfg = Config { name: "test", residual: 2, prior: PriorKind::CondMode, denoise: 0.0, bits_aux: 0.0 };
        let mut model = Model::new(cfg, 11);
        let test = Model::new(
            Config { name: "test", residual: 2, prior: PriorKind::CondMode, denoise: 0.0, bits_aux: 0.0 },
            12,
        );
        assert_eq!(test.prior_params.len(), MODES * 2 * (BITS + 1));
        let base = 0usize;
        model.prior_params[base] = 0.5;
        model.prior_params[base + 1] = 0.25;
        let a = model.prior_mean_for(&condition(0), 0);
        let b = model.prior_mean_for(&condition(1), 0);
        assert!((a[0] - (0.5 + 0.25 * condition(0)[0])).abs() < 1e-6);
        assert!((b[0] - (0.5 + 0.25 * condition(1)[0])).abs() < 1e-6);
        assert_eq!(model.prior_values(&condition(0)).len(), MODES * 2);
    }

    #[test]
    fn conditional_residual_kl_reduces_to_zero_at_matching_prior() {
        let mu = [0.4f32, -0.2];
        let logvar = [0.0f32, 0.0];
        let probs = [1.0f32, 0.0];
        let prior = [0.4f32, -0.2, 0.0, 0.0];
        let (dims, e1) = residual_kl_dims(&mu, &logvar, &probs, &prior, 2);
        assert!(dims.iter().all(|v| v.abs() < 1e-6));
        assert!((e1[0] - 0.4).abs() < 1e-6 && (e1[1] + 0.2).abs() < 1e-6);
    }
}
