//! E4.7：离散 mode 码本 + 连续残差混合 latent。
//!
//! 同一 16 条件 × 8 模式 × 7 位 toy、4 fold × 4 seed：`q(mode|c,y)` 是
//! `K` 类离散分类分布（训练用 straight-through Gumbel-max 采样，评估用 argmax
//! 传播/按后验采样），`q(r|c,y)` 是 `R` 维高斯；先验 `Uniform(K) × N(0,I)`，
//! 双线性解码器吃 `[onehot(mode), r]`。对照 K∈{4,8} 与 R∈{0,2,4}，检查把 mode
//! 走离散码本、残差走高斯能否缩小 E4.5/E4.6 的采样与先验缺口。

use super::data::{
    BITS, CONDITIONS, FOLDS, MODES, OUTPUTS, SEEDS, code_of_logits, condition, target,
    target_codes, train_conditions,
};
use super::net::{Dense, HIDDEN, bce_grad, exact_logits, normal_vec};
use crate::latent::util::next_unit;

const EPOCHS: usize = 300;
const LR: f32 = 0.004;
const KL_WARMUP: usize = 150;
const SAMPLE_DRAWS: usize = 4;
const PRIOR_SAMPLES: usize = 64;
const ACTIVE_KL: f64 = 0.01;
const T_CRIT_DF15: f64 = 2.131;
const LOGVAR_MIN: f32 = -6.0;
const LOGVAR_MAX: f32 = 2.0;
const MODE_TAU: f32 = 1.0;

#[derive(Clone, Copy)]
struct Config {
    name: &'static str,
    codes: usize,
    residual: usize,
    beta: f32,
}

const CONFIGS: &[Config] = &[
    Config { name: "k4-r0", codes: 4, residual: 0, beta: 1.0 },
    Config { name: "k4-r4", codes: 4, residual: 4, beta: 1.0 },
    Config { name: "k8-r0", codes: 8, residual: 0, beta: 1.0 },
    Config { name: "k8-r0-b05", codes: 8, residual: 0, beta: 0.5 },
    Config { name: "k8-r2", codes: 8, residual: 2, beta: 1.0 },
    Config { name: "k8-r4", codes: 8, residual: 4, beta: 1.0 },
    Config { name: "k8-r4-b05", codes: 8, residual: 4, beta: 0.5 },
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
    hyper1: Dense,
    hyper2: Dense,
    step: u32,
    rng: u64,
}

impl Model {
    fn new(cfg: Config, seed: u64) -> Self {
        Self {
            cfg,
            enc1: Dense::new(HIDDEN, BITS + OUTPUTS, seed ^ 0xE4A7_1001),
            mode_head: Dense::new(cfg.codes, HIDDEN, seed ^ 0xE4A7_2002),
            res_head: (cfg.residual > 0)
                .then(|| Dense::new(2 * cfg.residual, HIDDEN, seed ^ 0xE4A7_2A2A)),
            hyper1: Dense::new(HIDDEN, cfg.codes + cfg.residual, seed ^ 0xE4A7_3003),
            hyper2: Dense::new(BITS * OUTPUTS + OUTPUTS, HIDDEN, seed ^ 0xE4A7_4004),
            step: 0,
            rng: seed ^ 0xE4A7_5A5A,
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

    fn decode_logits(&self, c: &[f32], z: &[f32]) -> Vec<f32> {
        let hidden: Vec<f32> = self.hyper1.forward(z).iter().map(|v| v.tanh()).collect();
        let params = self.hyper2.forward(&hidden);
        let mut logits = vec![0.0f32; OUTPUTS];
        for (k, logit) in logits.iter_mut().enumerate() {
            let mut sum = params[BITS * OUTPUTS + k];
            for j in 0..BITS {
                sum += params[k * BITS + j] * c[j];
            }
            *logit = sum;
        }
        logits
    }

    fn latent_from_mode(&self, mode: usize, residual: &[f32]) -> Vec<f32> {
        let mut z = onehot(mode, self.cfg.codes);
        z.extend_from_slice(residual);
        z
    }

    fn decode_posterior_mean(&self, c: &[f32], p: &Encoded) -> Vec<f32> {
        let z = self.latent_from_mode(argmax(&p.mode_probs), &p.mu_r);
        self.decode_logits(c, &z)
    }

    fn sample_latent(&self, p: &Encoded, seed: &mut u64) -> Vec<f32> {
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
        self.latent_from_mode(mode, &r)
    }

    fn train(&mut self, fold: usize, shuffle_seed: u64) {
        let conds = train_conditions(fold);
        let samples: Vec<(usize, usize)> = conds
            .iter()
            .flat_map(|&c| (0..MODES).map(move |m| (c, m)))
            .collect();
        let mut order: Vec<usize> = (0..samples.len()).collect();
        let mut shuffle = shuffle_seed ^ 0xE4A7_5EED;
        for epoch in 0..EPOCHS {
            let beta = self.cfg.beta * ((epoch + 1) as f32 / KL_WARMUP as f32).min(1.0);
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

    fn train_step(&mut self, c: &[f32], y: &[f32], beta: f32) {
        let enc = self.posterior(c, y);
        let (soft, hard) = gumbel_softmax(&enc.mode_logits, &mut self.rng, MODE_TAU);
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
        let mut z = hard;
        z.extend_from_slice(&r);

        self.step += 1;
        let step = self.step;
        let hidden: Vec<f32> = self.hyper1.forward(&z).iter().map(|v| v.tanh()).collect();
        let params = self.hyper2.forward(&hidden);
        let mut logits = vec![0.0f32; OUTPUTS];
        for (k, logit) in logits.iter_mut().enumerate() {
            let mut sum = params[BITS * OUTPUTS + k];
            for j in 0..BITS {
                sum += params[k * BITS + j] * c[j];
            }
            *logit = sum;
        }
        let dlogits = bce_grad(&logits, y);
        let mut dparams = vec![0.0f32; BITS * OUTPUTS + OUTPUTS];
        for (k, &grad) in dlogits.iter().enumerate() {
            dparams[BITS * OUTPUTS + k] = grad;
            for j in 0..BITS {
                dparams[k * BITS + j] = grad * c[j];
            }
        }
        let dh = self.hyper2.backward(&hidden, &dparams, LR, step);
        let dh_pre: Vec<f32> = dh
            .iter()
            .zip(&hidden)
            .map(|(g, h)| g * (1.0 - h * h))
            .collect();
        let dz = self.hyper1.backward(&z, &dh_pre, LR, step);

        let codes = self.cfg.codes;
        let dz_mode = &dz[..codes];
        let dot: f32 = soft.iter().zip(dz_mode).map(|(p, g)| p * g).sum();
        let kl_mode = categorical_kl(&enc.mode_probs);
        let k_f = codes as f32;
        let mut dl_mode = vec![0.0f32; codes];
        for k in 0..codes {
            let st = soft[k] * (dz_mode[k] - dot) / MODE_TAU;
            let p = enc.mode_probs[k].max(1e-12);
            let kl_grad = enc.mode_probs[k] * ((p * k_f).ln() - kl_mode);
            dl_mode[k] = st + beta * kl_grad;
        }
        let mut d_hidden = self.mode_head.backward(&enc.hidden, &dl_mode, LR, step);

        if let Some(head) = &mut self.res_head {
            let mut dmu = vec![0.0f32; r_dim];
            let mut dlogvar = vec![0.0f32; r_dim];
            for d in 0..r_dim {
                let g = dz[codes + d];
                dmu[d] = g + beta * enc.mu_r[d];
                let kl_v = beta * 0.5 * (enc.sigma_r[d] * enc.sigma_r[d] - 1.0);
                let mut dlv = g * eps[d] * 0.5 * enc.sigma_r[d] + kl_v;
                let raw = enc.raw_logvar_r[d];
                if raw <= LOGVAR_MIN || raw >= LOGVAR_MAX {
                    dlv = 0.0;
                }
                dlogvar[d] = dlv;
            }
            let mut dparams_r = Vec::with_capacity(2 * r_dim);
            dparams_r.extend_from_slice(&dmu);
            dparams_r.extend_from_slice(&dlogvar);
            let dhr = head.backward(&enc.hidden, &dparams_r, LR, step);
            for i in 0..d_hidden.len() {
                d_hidden[i] += dhr[i];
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

#[derive(Clone, Copy, Default)]
struct Metrics {
    recon_seen: f64,
    recon_held: f64,
    sample_seen: f64,
    sample_held: f64,
    swap_seen: f64,
    swap_held: f64,
    probe_held: f64,
    prior_valid: f64,
    prior_modes: f64,
    kl: f64,
    kl_mode: f64,
    kl_res: f64,
    active_res: f64,
    sigma_res: f64,
}

fn exact_frac(ok: usize, total: usize) -> f64 {
    if total == 0 {
        0.0
    } else {
        ok as f64 / total as f64
    }
}

fn evaluate(model: &Model, fold: usize, seed: u64) -> Metrics {
    let held = FOLDS[fold];
    let train = train_conditions(fold);
    let mut eval_seed = 0xE4A7_E7A1 ^ ((fold as u64) << 20) ^ seed;
    let (mut mean_seen, mut mean_held, mut total_seen, mut total_held) = (0, 0, 0, 0);
    let (mut sample_seen, mut sample_held, mut sample_seen_total, mut sample_held_total) =
        (0, 0, 0, 0);
    for c in 0..CONDITIONS {
        let cv = condition(c);
        let is_held = held.contains(&c);
        for m in 0..MODES {
            let y = target(c, m);
            let p = model.posterior(&cv, &y);
            let ok = exact_logits(&model.decode_posterior_mean(&cv, &p), &y);
            if is_held {
                total_held += 1;
                mean_held += usize::from(ok);
            } else {
                total_seen += 1;
                mean_seen += usize::from(ok);
            }
            for _ in 0..SAMPLE_DRAWS {
                let z = model.sample_latent(&p, &mut eval_seed);
                let ok = exact_logits(&model.decode_logits(&cv, &z), &y);
                if is_held {
                    sample_held_total += 1;
                    sample_held += usize::from(ok);
                } else {
                    sample_seen_total += 1;
                    sample_seen += usize::from(ok);
                }
            }
        }
    }

    let (mut swap_seen, mut swap_seen_total, mut swap_held, mut swap_held_total) = (0, 0, 0, 0);
    for &c_src in &train {
        let src_c = condition(c_src);
        for m in 0..MODES {
            let p = model.posterior(&src_c, &target(c_src, m));
            let z = model.latent_from_mode(argmax(&p.mode_probs), &p.mu_r);
            for c_dst in 0..CONDITIONS {
                if c_dst == c_src {
                    continue;
                }
                let dst_c = condition(c_dst);
                let dst_y = target(c_dst, m);
                let ok = exact_logits(&model.decode_logits(&dst_c, &z), &dst_y);
                if held.contains(&c_dst) {
                    swap_held_total += 1;
                    swap_held += usize::from(ok);
                } else {
                    swap_seen_total += 1;
                    swap_seen += usize::from(ok);
                }
            }
        }
    }

    let mut probe_held = 0usize;
    let mut probe_total = 0usize;
    if model.cfg.residual > 0 {
        let r_dim = model.cfg.residual;
        let mut centroids = vec![vec![0.0f32; r_dim]; MODES];
        for &c in &train {
            let cv = condition(c);
            for m in 0..MODES {
                let p = model.posterior(&cv, &target(c, m));
                for d in 0..r_dim {
                    centroids[m][d] += p.mu_r[d] / train.len() as f32;
                }
            }
        }
        for &c in &held {
            let cv = condition(c);
            for m in 0..MODES {
                let p = model.posterior(&cv, &target(c, m));
                let mut best = (usize::MAX, f32::MAX);
                for (k, centroid) in centroids.iter().enumerate() {
                    let dist: f32 = p.mu_r.iter().zip(centroid).map(|(a, b)| (a - b) * (a - b)).sum();
                    if dist < best.1 {
                        best = (k, dist);
                    }
                }
                probe_total += 1;
                probe_held += usize::from(best.0 == m);
            }
        }
    }

    let (mut prior_valid, mut prior_total, mut prior_modes) = (0usize, 0usize, 0usize);
    for &c in &held {
        let cv = condition(c);
        let codes = target_codes(c);
        let mut hit = [false; MODES];
        for _ in 0..PRIOR_SAMPLES {
            let mode = ((next_unit(&mut eval_seed) * model.cfg.codes as f64) as usize)
                .min(model.cfg.codes - 1);
            let mut eps = vec![0.0f32; model.cfg.residual];
            if !eps.is_empty() {
                normal_vec(&mut eval_seed, &mut eps);
            }
            let z = model.latent_from_mode(mode, &eps);
            let code = code_of_logits(&model.decode_logits(&cv, &z));
            if let Some(pos) = codes.iter().position(|&v| v == code) {
                prior_valid += 1;
                hit[pos] = true;
            }
        }
        prior_total += PRIOR_SAMPLES;
        prior_modes += hit.iter().filter(|&&v| v).count();
    }

    let (mut kl_total, mut kl_mode_total, mut kl_res_total, mut sigma_res_total, mut kl_n) =
        (0.0f64, 0.0f64, 0.0f64, 0.0f64, 0usize);
    let mut dims = vec![0.0f64; model.cfg.residual];
    for &c in &train {
        let cv = condition(c);
        for m in 0..MODES {
            let p = model.posterior(&cv, &target(c, m));
            let kl_m = f64::from(categorical_kl(&p.mode_probs));
            let mut kl_r = 0.0f64;
            for d in 0..model.cfg.residual {
                let mu = f64::from(p.mu_r[d]);
                let sigma = f64::from(p.sigma_r[d]);
                let logvar = f64::from(p.logvar_r[d]);
                let kl = 0.5 * (mu * mu + sigma * sigma - 1.0 - logvar);
                dims[d] += kl;
                kl_r += kl;
                sigma_res_total += sigma;
            }
            kl_mode_total += kl_m;
            kl_res_total += kl_r;
            kl_total += kl_m + kl_r;
            kl_n += 1;
        }
    }
    let active_res = dims
        .iter()
        .filter(|&&v| v / kl_n.max(1) as f64 > ACTIVE_KL)
        .count() as f64;
    let sigma_res = if model.cfg.residual > 0 {
        sigma_res_total / (kl_n * model.cfg.residual).max(1) as f64
    } else {
        0.0
    };

    Metrics {
        recon_seen: exact_frac(mean_seen, total_seen),
        recon_held: exact_frac(mean_held, total_held),
        sample_seen: exact_frac(sample_seen, sample_seen_total),
        sample_held: exact_frac(sample_held, sample_held_total),
        swap_seen: exact_frac(swap_seen, swap_seen_total),
        swap_held: exact_frac(swap_held, swap_held_total),
        probe_held: exact_frac(probe_held, probe_total),
        prior_valid: exact_frac(prior_valid, prior_total),
        prior_modes: prior_modes as f64 / held.len().max(1) as f64,
        kl: kl_total / kl_n.max(1) as f64,
        kl_mode: kl_mode_total / kl_n.max(1) as f64,
        kl_res: kl_res_total / kl_n.max(1) as f64,
        active_res,
        sigma_res,
    }
}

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
    let diffs: Vec<f64> = candidate
        .iter()
        .zip(base)
        .map(|(a, b)| f(a) - f(b))
        .collect();
    let (m, lo, hi) = ci95(&diffs);
    format!("{m:+.3} [{lo:+.3},{hi:+.3}]")
}

pub(super) fn run() {
    let total = FOLDS.len() * SEEDS;
    println!(
        "E4.7 discrete codebook + continuous residual hybrid (16 conditions x 8 modes x {OUTPUTS} bits, 4 folds x {SEEDS} seeds = {total} models/variant; 95% model t-CI)"
    );
    let mut all: Vec<(&'static str, Vec<Metrics>)> = Vec::new();
    for &cfg in CONFIGS {
        let mut rows = Vec::with_capacity(total);
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let model_seed = 0xE4A7_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 4099 + 37);
                let mut model = Model::new(cfg, model_seed);
                model.train(fold, model_seed ^ 0xE4A7_0F01);
                rows.push(evaluate(&model, fold, model_seed));
            }
        }
        println!(
            "  {}: codes={} residual={} recon_seen={:.3} recon_held={:.3} sample_seen={:.3} sample_held={:.3} swap_seen={:.3} swap_held={:.3} probe_held={:.3} prior_valid={:.3} prior_modes={:.2}/{} kl={:.3} kl_mode={:.3} kl_res={:.3} active_res={:.2}/{} sigma_res={:.3}",
            cfg.name,
            cfg.codes,
            cfg.residual,
            field_mean(&rows, |m| m.recon_seen),
            field_mean(&rows, |m| m.recon_held),
            field_mean(&rows, |m| m.sample_seen),
            field_mean(&rows, |m| m.sample_held),
            field_mean(&rows, |m| m.swap_seen),
            field_mean(&rows, |m| m.swap_held),
            field_mean(&rows, |m| m.probe_held),
            field_mean(&rows, |m| m.prior_valid),
            field_mean(&rows, |m| m.prior_modes),
            MODES,
            field_mean(&rows, |m| m.kl),
            field_mean(&rows, |m| m.kl_mode),
            field_mean(&rows, |m| m.kl_res),
            field_mean(&rows, |m| m.active_res),
            cfg.residual,
            field_mean(&rows, |m| m.sigma_res),
        );
        println!(
            "    {} ci95: recon_held={} sample_held={} swap_held={} prior_valid={} kl={}",
            cfg.name,
            field_ci(&rows, |m| m.recon_held),
            field_ci(&rows, |m| m.sample_held),
            field_ci(&rows, |m| m.swap_held),
            field_ci(&rows, |m| m.prior_valid),
            field_ci(&rows, |m| m.kl),
        );
        all.push((cfg.name, rows));
    }
    let base = all
        .iter()
        .find(|(name, _)| *name == "k8-r0")
        .map(|(_, rows)| rows.clone())
        .expect("k8-r0 reference");
    for (name, rows) in &all {
        if *name == "k8-r0" {
            continue;
        }
        println!(
            "    delta_vs_k8-r0 {name}: recon_held={} sample_held={} swap_held={} prior_valid={}",
            delta_ci(rows, &base, |m| m.recon_held),
            delta_ci(rows, &base, |m| m.sample_held),
            delta_ci(rows, &base, |m| m.swap_held),
            delta_ci(rows, &base, |m| m.prior_valid),
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn categorical_kl_is_zero_at_uniform_and_log_k_at_vertex() {
        let k = 8usize;
        let uniform = vec![1.0f32 / k as f32; k];
        assert!(categorical_kl(&uniform).abs() < 1e-5);
        let mut vertex = vec![0.0f32; k];
        vertex[0] = 1.0;
        assert!((categorical_kl(&vertex) - (k as f32).ln()).abs() < 1e-4);
    }

    #[test]
    fn gumbel_softmax_returns_one_hot_and_normalised_soft() {
        let logits = [0.2f32, -0.1, 0.4, 0.0, 0.3, -0.5, 0.1, 0.2];
        let mut rng = 17u64;
        let (soft, hard) = gumbel_softmax(&logits, &mut rng, 1.0);
        assert_eq!(soft.len(), 8);
        assert_eq!(hard.len(), 8);
        assert!((soft.iter().sum::<f32>() - 1.0).abs() < 1e-5);
        assert_eq!(hard.iter().filter(|&&v| v == 1.0).count(), 1);
        assert_eq!(hard.iter().filter(|&&v| v == 0.0).count(), 7);
    }

    #[test]
    fn hybrid_model_decodes_both_residual_modes() {
        let cfg = Config { name: "test", codes: 8, residual: 2, beta: 1.0 };
        let model = Model::new(cfg, 7);
        let p = model.posterior(&condition(0), &target(0, 3));
        let logits = model.decode_posterior_mean(&condition(0), &p);
        assert_eq!(logits.len(), OUTPUTS);
        let z = model.latent_from_mode(5, &[0.1, -0.2]);
        assert_eq!(z.len(), cfg.codes + cfg.residual);
        assert_eq!(model.decode_logits(&condition(0), &z).len(), OUTPUTS);
    }
}
