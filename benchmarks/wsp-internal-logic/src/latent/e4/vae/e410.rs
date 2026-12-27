//! E4.10：E4.9 先验缺口修复的非仿射结构 / 新种子外推检验。
//!
//! E4.9 的修复依赖 toy 的模式仿射结构（每 mode 仿射头 `W_k c + b_k` + 线性条件先验
//! 均值）。这里把条件变换换成保持可枚举性与 3 位可见 mode 签名的二次非线性：
//! `w = flip * rotate(c,mode)`，前 4 位经三角 XOR 映射 `(-w0w1, -w1w2, -w2w3, w3)`，
//! 该映射在每个 mode 上是双射但不在仿射特征张成内。特征表示可选 raw（4 维）、
//! cycle（4 维 + 4 个邻接二次项，8 维）或 quadratic（4 维 + 6 个两两乘积，10 维）；
//! 解码器仍为 per-mode 仿射头，先验仍为条件-模式线性均值。同一 10 配置在 `dev`
//! （E4.9 相同种子前缀）与 `fresh`（全新种子）两个 16 模型家族上复测，检验：
//! (1) affine-raw 配置能否精确复现 E4.9 对照；(2) 可辨识二次特征能否恢复非线性
//! 任务的 recon/swap/prior；(3) 全二次特征是否因训练条件秩亏而失败；(4) 结果是否
//! 依赖固定种子。

use super::data::{
    BITS, CONDITIONS, FOLDS, MODES, OUTPUTS, SEEDS, code_of_logits, condition, target,
    target_codes, train_conditions,
};
use super::net::{Dense, HIDDEN, bce_grad, exact_logits, normal_vec};
use crate::latent::util::next_unit;

const EPOCHS: usize = 800;
const LR: f32 = 0.004;
const KL_WARMUP: usize = 150;
const PRIOR_SAMPLES: usize = 64;
const PRIOR_DRAWS: usize = 8;
const ACTIVE_KL: f64 = 0.01;
const LOGVAR_MIN: f32 = -6.0;
const LOGVAR_MAX: f32 = 2.0;
const MODE_TAU: f32 = 1.0;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Task {
    Affine,
    Quadratic,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Features {
    Raw,
    Cycle,
    Quadratic,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum PriorKind {
    Zero,
    CondMode,
}

#[derive(Clone, Copy)]
struct Config {
    name: &'static str,
    task: Task,
    features: Features,
    residual: usize,
    prior: PriorKind,
    denoise: f32,
    bits_aux: f32,
}

const CONFIGS: &[Config] = &[
    Config {
        name: "affine-raw-p0",
        task: Task::Affine,
        features: Features::Raw,
        residual: 4,
        prior: PriorKind::Zero,
        denoise: 0.0,
        bits_aux: 0.0,
    },
    Config {
        name: "affine-raw-p0-bits-dn",
        task: Task::Affine,
        features: Features::Raw,
        residual: 4,
        prior: PriorKind::Zero,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "affine-raw-best",
        task: Task::Affine,
        features: Features::Raw,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "affine-cycle-best",
        task: Task::Affine,
        features: Features::Cycle,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "affine-quad-best",
        task: Task::Affine,
        features: Features::Quadratic,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "quad-raw-best",
        task: Task::Quadratic,
        features: Features::Raw,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "quad-cycle-p0",
        task: Task::Quadratic,
        features: Features::Cycle,
        residual: 4,
        prior: PriorKind::Zero,
        denoise: 0.0,
        bits_aux: 0.0,
    },
    Config {
        name: "quad-cycle-p0-bits-dn",
        task: Task::Quadratic,
        features: Features::Cycle,
        residual: 4,
        prior: PriorKind::Zero,
        denoise: 1.0,
        bits_aux: 1.5,
    },
    Config {
        name: "quad-cycle-cp-bits",
        task: Task::Quadratic,
        features: Features::Cycle,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 0.0,
        bits_aux: 1.5,
    },
    Config {
        name: "quad-cycle-best",
        task: Task::Quadratic,
        features: Features::Cycle,
        residual: 4,
        prior: PriorKind::CondMode,
        denoise: 1.0,
        bits_aux: 1.5,
    },
];

const QUAD_PAIRS: [(usize, usize); 6] = [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)];
const CYCLE_PAIRS: [(usize, usize); 4] = [(0, 1), (1, 2), (2, 3), (3, 0)];

fn feature_dim(features: Features) -> usize {
    match features {
        Features::Raw => BITS,
        Features::Cycle => BITS + CYCLE_PAIRS.len(),
        Features::Quadratic => BITS + QUAD_PAIRS.len(),
    }
}

fn feature_vec(c: &[f32], features: Features) -> Vec<f32> {
    let mut out = c.to_vec();
    match features {
        Features::Raw => {}
        Features::Cycle => {
            for (i, j) in CYCLE_PAIRS {
                out.push(c[i] * c[j]);
            }
        }
        Features::Quadratic => {
            for (i, j) in QUAD_PAIRS {
                out.push(c[i] * c[j]);
            }
        }
    }
    out
}

/// 二次非线性目标：每 mode 先旋转/翻转条件，再经三角 XOR 映射（每 mode 上双射，
/// 二次项不在 raw 仿射张成内），最后 3 位仍为可见 mode 签名。
fn target_for(task: Task, c_index: usize, mode: usize) -> [f32; OUTPUTS] {
    match task {
        Task::Affine => target(c_index, mode),
        Task::Quadratic => {
            let c = condition(c_index);
            let shift = mode & 3;
            let flip = if mode & 4 == 0 { 1.0f32 } else { -1.0f32 };
            let mut r = [0.0f32; BITS];
            for (i, value) in r.iter_mut().enumerate() {
                *value = c[(i + shift) % BITS];
            }
            let base = target(c_index, mode);
            let mut out = [0.0f32; OUTPUTS];
            out[0] = flip * (-r[0] * r[1]);
            out[1] = flip * (-r[1] * r[2]);
            out[2] = flip * (-r[2] * r[3]);
            out[3] = flip * r[3];
            out[4..].copy_from_slice(&base[4..]);
            out
        }
    }
}

fn codes_for(task: Task, c_index: usize) -> Vec<usize> {
    match task {
        Task::Affine => target_codes(c_index),
        Task::Quadratic => (0..MODES)
            .map(|m| {
                let y = target_for(Task::Quadratic, c_index, m);
                let mut code = 0usize;
                for (k, value) in y.iter().enumerate() {
                    if *value > 0.0 {
                        code |= 1 << k;
                    }
                }
                code
            })
            .collect(),
    }
}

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
        dims[d] = 0.5 * (mu[d] * mu[d] - 2.0 * mu[d] * e1[d] + e2[d] + var * var - 1.0 - logvar[d]);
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
    fd: usize,
    msg: usize,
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
        let fd = feature_dim(cfg.features);
        let msg = OUTPUTS * (fd + 1);
        let prior_len = match cfg.prior {
            PriorKind::Zero => 0,
            PriorKind::CondMode => MODES * r * (fd + 1),
        };
        let mut mode_w = vec![0.0f32; MODES * msg];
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
            fd,
            msg,
            enc1: Dense::new(HIDDEN, fd + OUTPUTS, seed ^ 0xE4A9_1001),
            mode_head: Dense::new(MODES, HIDDEN, seed ^ 0xE4A9_2002),
            res_head: (r > 0).then(|| Dense::new(2 * r, HIDDEN, seed ^ 0xE4A9_2A2A)),
            mode_w,
            mode_m: vec![0.0f32; MODES * msg],
            mode_v: vec![0.0f32; MODES * msg],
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
        let f = feature_vec(c, self.cfg.features);
        let mut input = Vec::with_capacity(self.fd + OUTPUTS);
        input.extend_from_slice(&f);
        input.extend_from_slice(y);
        let hidden: Vec<f32> = self.enc1.forward(&input).iter().map(|v| v.tanh()).collect();
        let mode_logits = self.mode_head.forward(&hidden);
        let mode_probs = softmax(&mode_logits);
        let (mu_r, raw_logvar_r, logvar_r, sigma_r) = if let Some(head) = &self.res_head {
            let p = head.forward(&hidden);
            let r = self.cfg.residual;
            let mu = p[..r].to_vec();
            let raw = p[r..].to_vec();
            let logvar: Vec<f32> = raw
                .iter()
                .map(|&v| v.clamp(LOGVAR_MIN, LOGVAR_MAX))
                .collect();
            let sigma: Vec<f32> = logvar.iter().map(|&v| (0.5 * v).exp()).collect();
            (mu, raw, logvar, sigma)
        } else {
            (Vec::new(), Vec::new(), Vec::new(), Vec::new())
        };
        Encoded {
            hidden,
            mode_logits,
            mode_probs,
            mu_r,
            raw_logvar_r,
            logvar_r,
            sigma_r,
        }
    }

    fn prior_mean_for(&self, c: &[f32], mode: usize) -> Vec<f32> {
        let r = self.cfg.residual;
        if r == 0 {
            return Vec::new();
        }
        match self.cfg.prior {
            PriorKind::Zero => vec![0.0f32; r],
            PriorKind::CondMode => {
                let f = feature_vec(c, self.cfg.features);
                let stride = r * (self.fd + 1);
                let off = mode * stride;
                let mut out = vec![0.0f32; r];
                for (d, value) in out.iter_mut().enumerate() {
                    let base = off + d * (self.fd + 1);
                    let mut sum = self.prior_params[base];
                    for (j, &fj) in f.iter().enumerate() {
                        sum += self.prior_params[base + 1 + j] * fj;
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
        let f = feature_vec(c, self.cfg.features);
        let off = mode * self.msg;
        let r_dim = self.cfg.residual;
        let mut logits = vec![0.0f32; OUTPUTS];
        for (out, logit) in logits.iter_mut().enumerate() {
            let b = off + out * (self.fd + 1);
            let mut sum = self.mode_w[b];
            for (j, &fj) in f.iter().enumerate() {
                sum += self.mode_w[b + 1 + j] * fj;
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
                let y = target_for(self.cfg.task, c_index, mode);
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
        let f = feature_vec(c, self.cfg.features);
        let mut grad = vec![0.0f32; self.prior_params.len()];
        for k in 0..MODES {
            for d in 0..r {
                let m = prior_pair[k * r + d];
                let gm = beta_res * probs[k] * (m - mu[d]);
                let base = k * r * (self.fd + 1) + d * (self.fd + 1);
                grad[base] += gm;
                for (j, &fj) in f.iter().enumerate() {
                    grad[base + 1 + j] += gm * fj;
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
        let f = feature_vec(c, self.cfg.features);
        let mut base_all = Vec::with_capacity(MODES * OUTPUTS);
        for k in 0..MODES {
            let off = k * self.msg;
            for out in 0..OUTPUTS {
                let b = off + out * (self.fd + 1);
                let mut sum = self.mode_w[b];
                for (j, &fj) in f.iter().enumerate() {
                    sum += self.mode_w[b + 1 + j] * fj;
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
        let mut g_mode = vec![0.0f32; self.msg];
        for out in 0..OUTPUTS {
            g_mode[out * (self.fd + 1)] = dlogits[out];
            for (j, &fj) in f.iter().enumerate() {
                g_mode[out * (self.fd + 1) + 1 + j] = dlogits[out] * fj;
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
            let mut gd = vec![0.0f32; self.msg];
            for out in 0..OUTPUTS {
                gd[out * (self.fd + 1)] = alpha * dp[out];
                for (j, &fj) in f.iter().enumerate() {
                    gd[out * (self.fd + 1) + 1 + j] = alpha * dp[out] * fj;
                }
                for d in 0..r_dim {
                    g_res[out * r_dim + d] += alpha * dp[out] * rp[d];
                }
            }
            if kd == hard_idx {
                for i in 0..self.msg {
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
                dz_bits[k] = alpha * (0..3).map(|b| db[b] * self.bits_w[k * 3 + b]).sum::<f32>();
            }
            adam_update(
                &mut self.bits_w,
                &mut self.bits_m,
                &mut self.bits_v,
                &g_bits,
                step,
            );
        }
        let off = hard_idx * self.msg;
        let mut sel_mode = vec![0.0f32; self.msg];
        let mut sel_m = vec![0.0f32; self.msg];
        let mut sel_v = vec![0.0f32; self.msg];
        sel_mode.copy_from_slice(&self.mode_w[off..off + self.msg]);
        sel_m.copy_from_slice(&self.mode_m[off..off + self.msg]);
        sel_v.copy_from_slice(&self.mode_v[off..off + self.msg]);
        adam_update(&mut sel_mode, &mut sel_m, &mut sel_v, &g_mode, step);
        self.mode_w[off..off + self.msg].copy_from_slice(&sel_mode);
        self.mode_m[off..off + self.msg].copy_from_slice(&sel_m);
        self.mode_v[off..off + self.msg].copy_from_slice(&sel_v);
        if let Some((kd, gd)) = extra_denoise {
            let off2 = kd * self.msg;
            let mut w2 = vec![0.0f32; self.msg];
            let mut m2 = vec![0.0f32; self.msg];
            let mut v2 = vec![0.0f32; self.msg];
            w2.copy_from_slice(&self.mode_w[off2..off2 + self.msg]);
            m2.copy_from_slice(&self.mode_m[off2..off2 + self.msg]);
            v2.copy_from_slice(&self.mode_v[off2..off2 + self.msg]);
            adam_update(&mut w2, &mut m2, &mut v2, &gd, step);
            self.mode_w[off2..off2 + self.msg].copy_from_slice(&w2);
            self.mode_m[off2..off2 + self.msg].copy_from_slice(&m2);
            self.mode_v[off2..off2 + self.msg].copy_from_slice(&v2);
        }
        if r_dim > 0 {
            adam_update(
                &mut self.res_w,
                &mut self.res_m,
                &mut self.res_v,
                &g_res,
                step,
            );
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
            let (_kl_dims, e1) = residual_kl_dims(
                &enc.mu_r,
                &enc.logvar_r,
                &enc.mode_probs,
                &prior_pair,
                r_dim,
            );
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
        let mut input = Vec::with_capacity(self.fd + OUTPUTS);
        input.extend_from_slice(&f);
        input.extend_from_slice(y);
        let _ = self.enc1.backward(&input, &dpre, LR, step);
    }
}

mod eval;
pub(super) fn run() {
    eval::run();
}

#[cfg(test)]
mod tests;
