//! E4.6：缩小随机隐变量采样/先验缺口。
//!
//! 同一 16 条件 × 8 模式 × 7 位 toy、同 4 fold × 4 seed 与双线性解码器，扫
//! KL 权重 β∈{0.5,1,2,4}，并加一个条件高斯先验 `N(Ac+b, I)` 变体；指标沿用
//! E4.5（后验均值/随机采样/交换/先验采样），条件先验的交换与探针使用扣除先验
//! 均值后的残余 `z-m(c)`，先验采样用 `m(c)+ε`。

use super::data::{
    BITS, CONDITIONS, FOLDS, MODES, OUTPUTS, SEEDS, code_of_logits, condition, target,
    target_codes, train_conditions,
};
use super::net::{Dense, HIDDEN, LATENT, bce_grad, exact_logits, normal_vec};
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

#[derive(Clone, Copy)]
struct Config {
    name: &'static str,
    beta: f32,
    conditional_prior: bool,
}

const CONFIGS: &[Config] = &[
    Config {
        name: "beta0.5",
        beta: 0.5,
        conditional_prior: false,
    },
    Config {
        name: "beta1",
        beta: 1.0,
        conditional_prior: false,
    },
    Config {
        name: "beta2",
        beta: 2.0,
        conditional_prior: false,
    },
    Config {
        name: "beta4",
        beta: 4.0,
        conditional_prior: false,
    },
    Config {
        name: "condprior-beta1",
        beta: 1.0,
        conditional_prior: true,
    },
];

struct PriorMean {
    w: Vec<f32>,
    b: Vec<f32>,
    mw: Vec<f32>,
    vw: Vec<f32>,
    mb: Vec<f32>,
    vb: Vec<f32>,
}

impl PriorMean {
    fn zero() -> Self {
        let area = LATENT * BITS;
        Self {
            w: vec![0.0; area],
            b: vec![0.0; LATENT],
            mw: vec![0.0; area],
            vw: vec![0.0; area],
            mb: vec![0.0; LATENT],
            vb: vec![0.0; LATENT],
        }
    }

    fn mean(&self, c: &[f32]) -> Vec<f32> {
        (0..LATENT)
            .map(|d| {
                let mut sum = self.b[d];
                for j in 0..BITS {
                    sum += self.w[d * BITS + j] * c[j];
                }
                sum
            })
            .collect()
    }

    fn backward(&mut self, c: &[f32], dm: &[f32], lr: f32, step: u32) {
        let corr1 = 1.0 - 0.9f32.powi(step as i32);
        let corr2 = 1.0 - 0.999f32.powi(step as i32);
        let eps = 1e-8f32;
        for d in 0..LATENT {
            let g = dm[d];
            let m = 0.9 * self.mb[d] + 0.1 * g;
            let v = 0.999 * self.vb[d] + 0.001 * g * g;
            self.mb[d] = m;
            self.vb[d] = v;
            self.b[d] -= lr * (m / corr1) / ((v / corr2).sqrt() + eps);
            for j in 0..BITS {
                let idx = d * BITS + j;
                let grad = g * c[j];
                let m = 0.9 * self.mw[idx] + 0.1 * grad;
                let v = 0.999 * self.vw[idx] + 0.001 * grad * grad;
                self.mw[idx] = m;
                self.vw[idx] = v;
                self.w[idx] -= lr * (m / corr1) / ((v / corr2).sqrt() + eps);
            }
        }
    }
}

struct Encoded {
    hidden: Vec<f32>,
    mu: Vec<f32>,
    raw_logvar: Vec<f32>,
    logvar: Vec<f32>,
    sigma: Vec<f32>,
}

struct Model {
    cfg: Config,
    enc1: Dense,
    enc2: Dense,
    hyper1: Dense,
    hyper2: Dense,
    prior: Option<PriorMean>,
    step: u32,
    rng: u64,
}

impl Model {
    fn new(cfg: Config, seed: u64) -> Self {
        Self {
            cfg,
            enc1: Dense::new(HIDDEN, BITS + OUTPUTS, seed ^ 0xE4A5_1001),
            enc2: Dense::new(2 * LATENT, HIDDEN, seed ^ 0xE4A5_2002),
            hyper1: Dense::new(HIDDEN, LATENT, seed ^ 0xE4A5_3003),
            hyper2: Dense::new(BITS * OUTPUTS + OUTPUTS, HIDDEN, seed ^ 0xE4A5_4004),
            prior: cfg.conditional_prior.then(PriorMean::zero),
            step: 0,
            rng: seed ^ 0xE4A5_5A5A,
        }
    }

    fn encoded(&self, c: &[f32], y: &[f32]) -> Encoded {
        let mut input = Vec::with_capacity(BITS + OUTPUTS);
        input.extend_from_slice(c);
        input.extend_from_slice(y);
        let hidden: Vec<f32> = self.enc1.forward(&input).iter().map(|v| v.tanh()).collect();
        let params = self.enc2.forward(&hidden);
        let mu = params[..LATENT].to_vec();
        let raw_logvar = params[LATENT..].to_vec();
        let logvar: Vec<f32> = raw_logvar
            .iter()
            .map(|&v| v.clamp(LOGVAR_MIN, LOGVAR_MAX))
            .collect();
        let sigma: Vec<f32> = logvar.iter().map(|&v| (0.5 * v).exp()).collect();
        Encoded {
            hidden,
            mu,
            raw_logvar,
            logvar,
            sigma,
        }
    }

    fn posterior(&self, c: &[f32], y: &[f32]) -> (Vec<f32>, Vec<f32>, Vec<f32>) {
        let enc = self.encoded(c, y);
        (enc.mu, enc.sigma, enc.logvar)
    }

    fn prior_mean(&self, c: &[f32]) -> Vec<f32> {
        self.prior
            .as_ref()
            .map_or_else(|| vec![0.0f32; LATENT], |p| p.mean(c))
    }

    fn residual(&self, c: &[f32], mu: &[f32]) -> Vec<f32> {
        let m = self.prior_mean(c);
        mu.iter().zip(m).map(|(a, b)| a - b).collect()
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

    fn sample_z(&self, mu: &[f32], sigma: &[f32], seed: &mut u64) -> Vec<f32> {
        let mut eps = vec![0.0f32; LATENT];
        normal_vec(seed, &mut eps);
        mu.iter()
            .zip(sigma)
            .zip(eps)
            .map(|((&m, &s), e)| m + s * e)
            .collect()
    }

    fn train(&mut self, fold: usize, shuffle_seed: u64) {
        let conds = train_conditions(fold);
        let samples: Vec<(usize, usize)> = conds
            .iter()
            .flat_map(|&c| (0..MODES).map(move |m| (c, m)))
            .collect();
        let mut order: Vec<usize> = (0..samples.len()).collect();
        let mut shuffle = shuffle_seed ^ 0xE4A5_5EED;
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
        let enc = self.encoded(c, y);
        let mut eps = vec![0.0f32; LATENT];
        normal_vec(&mut self.rng, &mut eps);
        let z: Vec<f32> = enc
            .mu
            .iter()
            .zip(&enc.sigma)
            .zip(&eps)
            .map(|((&m, &s), e)| m + s * e)
            .collect();
        self.step += 1;
        let step = self.step;
        let hidden: Vec<f32> = self.hyper1.forward(&z).iter().map(|v| v.tanh()).collect();
        let params = self.hyper2.forward(&hidden);
        let logits = {
            let mut out = vec![0.0f32; OUTPUTS];
            for (k, logit) in out.iter_mut().enumerate() {
                let mut sum = params[BITS * OUTPUTS + k];
                for j in 0..BITS {
                    sum += params[k * BITS + j] * c[j];
                }
                *logit = sum;
            }
            out
        };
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
        let prior_m = self.prior_mean(c);
        let mut dmu = vec![0.0f32; LATENT];
        let mut dlogvar = vec![0.0f32; LATENT];
        let mut dm = vec![0.0f32; LATENT];
        for d in 0..LATENT {
            let diff = enc.mu[d] - prior_m[d];
            let kl_mu = beta * diff;
            let kl_logvar = beta * 0.5 * (enc.sigma[d] * enc.sigma[d] - 1.0);
            dmu[d] = kl_mu + dz[d];
            dlogvar[d] = kl_logvar + dz[d] * eps[d] * 0.5 * enc.sigma[d];
            let raw = enc.raw_logvar[d];
            if raw <= LOGVAR_MIN || raw >= LOGVAR_MAX {
                dlogvar[d] = 0.0;
            }
            dm[d] = -kl_mu;
        }
        if let Some(prior) = &mut self.prior {
            prior.backward(c, &dm, LR, step);
        }
        let mut dparams = Vec::with_capacity(2 * LATENT);
        dparams.extend_from_slice(&dmu);
        dparams.extend_from_slice(&dlogvar);
        let d_enc_hidden = self.enc2.backward(&enc.hidden, &dparams, LR, step);
        let d_enc_pre: Vec<f32> = d_enc_hidden
            .iter()
            .zip(&enc.hidden)
            .map(|(g, h)| g * (1.0 - h * h))
            .collect();
        let mut input = Vec::with_capacity(BITS + OUTPUTS);
        input.extend_from_slice(c);
        input.extend_from_slice(y);
        let _ = self.enc1.backward(&input, &d_enc_pre, LR, step);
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
    active_dims: f64,
    sigma: f64,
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
    let mut eval_seed = 0xE4A5_E7A1 ^ ((fold as u64) << 20) ^ seed;
    let (mut mean_seen, mut mean_held, mut total_seen, mut total_held) = (0, 0, 0, 0);
    let (mut sample_seen, mut sample_held, mut sample_seen_total, mut sample_held_total) =
        (0, 0, 0, 0);
    for c in 0..CONDITIONS {
        let cv = condition(c);
        let is_held = held.contains(&c);
        for m in 0..MODES {
            let y = target(c, m);
            let (mu, sigma, _) = model.posterior(&cv, &y);
            let ok = exact_logits(&model.decode_logits(&cv, &mu), &y);
            if is_held {
                total_held += 1;
                mean_held += usize::from(ok);
            } else {
                total_seen += 1;
                mean_seen += usize::from(ok);
            }
            for _ in 0..SAMPLE_DRAWS {
                let z = model.sample_z(&mu, &sigma, &mut eval_seed);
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
            let src_y = target(c_src, m);
            let (src_mu, _, _) = model.posterior(&src_c, &src_y);
            let residual = model.residual(&src_c, &src_mu);
            for c_dst in 0..CONDITIONS {
                if c_dst == c_src {
                    continue;
                }
                let dst_c = condition(c_dst);
                let dst_y = target(c_dst, m);
                let dst_prior = model.prior_mean(&dst_c);
                let z: Vec<f32> = dst_prior
                    .iter()
                    .zip(&residual)
                    .map(|(p, r)| p + r)
                    .collect();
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
    let mut centroids = vec![vec![0.0f32; LATENT]; MODES];
    for &c in &train {
        let cv = condition(c);
        for m in 0..MODES {
            let (mu, _, _) = model.posterior(&cv, &target(c, m));
            let r = model.residual(&cv, &mu);
            for d in 0..LATENT {
                centroids[m][d] += r[d] / train.len() as f32;
            }
        }
    }
    for &c in &held {
        let cv = condition(c);
        for m in 0..MODES {
            let (mu, _, _) = model.posterior(&cv, &target(c, m));
            let r = model.residual(&cv, &mu);
            let mut best = (usize::MAX, f32::MAX);
            for (k, centroid) in centroids.iter().enumerate() {
                let dist: f32 = r.iter().zip(centroid).map(|(a, b)| (a - b) * (a - b)).sum();
                if dist < best.1 {
                    best = (k, dist);
                }
            }
            probe_total += 1;
            probe_held += usize::from(best.0 == m);
        }
    }

    let (mut prior_valid, mut prior_total, mut prior_modes) = (0usize, 0usize, 0usize);
    for &c in &held {
        let cv = condition(c);
        let codes = target_codes(c);
        let m = model.prior_mean(&cv);
        let mut hit = [false; MODES];
        for _ in 0..PRIOR_SAMPLES {
            let mut eps = vec![0.0f32; LATENT];
            normal_vec(&mut eval_seed, &mut eps);
            let z: Vec<f32> = m.iter().zip(eps).map(|(a, b)| a + b).collect();
            let code = code_of_logits(&model.decode_logits(&cv, &z));
            if let Some(pos) = codes.iter().position(|&v| v == code) {
                prior_valid += 1;
                hit[pos] = true;
            }
        }
        prior_total += PRIOR_SAMPLES;
        prior_modes += hit.iter().filter(|&&v| v).count();
    }

    let (mut kl_total, mut sigma_total, mut kl_n) = (0.0f64, 0.0f64, 0usize);
    let mut dims = [0.0f64; LATENT];
    for &c in &train {
        let cv = condition(c);
        for m in 0..MODES {
            let (mu, sigma, logvar) = model.posterior(&cv, &target(c, m));
            let pm = model.prior_mean(&cv);
            for d in 0..LATENT {
                let diff = f64::from(mu[d] - pm[d]);
                let kl = 0.5
                    * (diff * diff + f64::from(sigma[d] * sigma[d]) - 1.0 - f64::from(logvar[d]));
                dims[d] += kl;
                kl_total += kl;
                sigma_total += f64::from(sigma[d]);
            }
            kl_n += 1;
        }
    }
    let active_dims = dims
        .iter()
        .filter(|&&v| v / kl_n.max(1) as f64 > ACTIVE_KL)
        .count() as f64;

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
        active_dims,
        sigma: sigma_total / (kl_n * LATENT).max(1) as f64,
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
        "E4.6 sampling/prior gap sweep (16 conditions x 8 modes x {OUTPUTS} bits, 4 folds x {SEEDS} seeds = {total} models/variant; 95% model t-CI)"
    );
    let mut all: Vec<(&'static str, Vec<Metrics>)> = Vec::new();
    for &cfg in CONFIGS {
        let mut rows = Vec::with_capacity(total);
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let model_seed = 0xE4A5_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 4099 + 37);
                let mut model = Model::new(cfg, model_seed);
                model.train(fold, model_seed ^ 0xE4A5_0F01);
                rows.push(evaluate(&model, fold, model_seed));
            }
        }
        println!(
            "  {}: recon_seen={:.3} recon_held={:.3} sample_seen={:.3} sample_held={:.3} swap_seen={:.3} swap_held={:.3} probe_held={:.3} prior_valid={:.3} prior_modes={:.2}/{} kl={:.3} active_dims={:.2}/{} sigma={:.3}",
            cfg.name,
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
            field_mean(&rows, |m| m.active_dims),
            LATENT,
            field_mean(&rows, |m| m.sigma)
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
        .find(|(name, _)| *name == "beta1")
        .map(|(_, rows)| rows.clone())
        .expect("beta1 reference");
    for (name, rows) in &all {
        if *name == "beta1" {
            continue;
        }
        println!(
            "    delta_vs_beta1 {name}: recon_held={} sample_held={} swap_held={} prior_valid={}",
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
    fn zero_prior_mean_starts_at_origin() {
        let p = PriorMean::zero();
        let c = condition(0);
        assert!(p.mean(&c).iter().all(|v| v.abs() < 1e-12));
    }

    #[test]
    fn condprior_model_decode_matches_shape() {
        let cfg = Config {
            name: "test",
            beta: 1.0,
            conditional_prior: true,
        };
        let model = Model::new(cfg, 7);
        let logits = model.decode_logits(&condition(0), &[0.0; LATENT]);
        assert_eq!(logits.len(), OUTPUTS);
        assert!(model.prior_mean(&condition(0)).iter().all(|v| *v == 0.0));
        assert!(super::super::net::sigmoid(0.0) > 0.5 - 1e-6);
    }
}
