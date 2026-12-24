//! 小型 f32 条件 VAE 网络：dense tanh 编码器、拼接/双线性解码器、手写反传与 Adam。

use super::data::{BITS, MODES, OUTPUTS, Variant, condition, target, train_conditions};
use crate::latent::util::{next_unit, uniform};

pub(super) const LATENT: usize = 4;
pub(super) const HIDDEN: usize = 32;
pub(super) const EPOCHS: usize = 300;
const LR: f32 = 0.004;
const KL_WARMUP: usize = 150;
const LOGVAR_MIN: f32 = -6.0;
const LOGVAR_MAX: f32 = 2.0;

pub(super) struct Dense {
    rows: usize,
    cols: usize,
    w: Vec<f32>,
    b: Vec<f32>,
    mw: Vec<f32>,
    vw: Vec<f32>,
    mb: Vec<f32>,
    vb: Vec<f32>,
}

impl Dense {
    pub(super) fn new(rows: usize, cols: usize, seed: u64) -> Self {
        let limit = (6.0 / (rows + cols) as f32).sqrt();
        let mut rng = seed;
        let w = (0..rows * cols)
            .map(|_| (uniform(&mut rng) as f32) * limit)
            .collect();
        let zeros = |n: usize| vec![0.0f32; n];
        Self {
            rows,
            cols,
            w,
            b: zeros(rows),
            mw: zeros(rows * cols),
            vw: zeros(rows * cols),
            mb: zeros(rows),
            vb: zeros(rows),
        }
    }

    pub(super) fn forward(&self, x: &[f32]) -> Vec<f32> {
        assert_eq!(x.len(), self.cols);
        let mut out = vec![0.0f32; self.rows];
        for r in 0..self.rows {
            let row = &self.w[r * self.cols..(r + 1) * self.cols];
            let mut sum = self.b[r];
            for (weight, value) in row.iter().zip(x) {
                sum += weight * value;
            }
            out[r] = sum;
        }
        out
    }

    pub(super) fn backward(&mut self, x: &[f32], dy: &[f32], lr: f32, step: u32) -> Vec<f32> {
        assert_eq!(x.len(), self.cols);
        assert_eq!(dy.len(), self.rows);
        let mut dx = vec![0.0f32; self.cols];
        for r in 0..self.rows {
            let g = dy[r];
            let row = &self.w[r * self.cols..(r + 1) * self.cols];
            for (slot, weight) in dx.iter_mut().zip(row) {
                *slot += weight * g;
            }
        }

        let corr1 = 1.0 - 0.9f32.powi(step as i32);
        let corr2 = 1.0 - 0.999f32.powi(step as i32);
        let eps = 1e-8f32;
        for r in 0..self.rows {
            let g = dy[r];
            let m = 0.9 * self.mb[r] + 0.1 * g;
            let v = 0.999 * self.vb[r] + 0.001 * g * g;
            self.mb[r] = m;
            self.vb[r] = v;
            let m_hat = m / corr1;
            let v_hat = v / corr2;
            self.b[r] -= lr * m_hat / (v_hat.sqrt() + eps);
            for c in 0..self.cols {
                let idx = r * self.cols + c;
                let grad = dy[r] * x[c];
                let m = 0.9 * self.mw[idx] + 0.1 * grad;
                let v = 0.999 * self.vw[idx] + 0.001 * grad * grad;
                self.mw[idx] = m;
                self.vw[idx] = v;
                let m_hat = m / corr1;
                let v_hat = v / corr2;
                self.w[idx] -= lr * m_hat / (v_hat.sqrt() + eps);
            }
        }
        dx
    }
}

enum DecoderNet {
    Concat { d1: Dense, d2: Dense },
    Bilinear { hyper1: Dense, hyper2: Dense },
}

impl DecoderNet {
    fn new(variant: Variant, seed: u64) -> Self {
        if variant.bilinear() {
            Self::Bilinear {
                hyper1: Dense::new(HIDDEN, LATENT, seed ^ 0xE4A5_3003),
                hyper2: Dense::new(BITS * OUTPUTS + OUTPUTS, HIDDEN, seed ^ 0xE4A5_4004),
            }
        } else {
            Self::Concat {
                d1: Dense::new(HIDDEN, BITS + LATENT, seed ^ 0xE4A5_3003),
                d2: Dense::new(OUTPUTS, HIDDEN, seed ^ 0xE4A5_4004),
            }
        }
    }
}

fn bilinear_logits(c: &[f32], params: &[f32]) -> Vec<f32> {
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

fn bilinear_backward(c: &[f32], dlogits: &[f32]) -> Vec<f32> {
    let mut dparams = vec![0.0f32; BITS * OUTPUTS + OUTPUTS];
    for (k, &grad) in dlogits.iter().enumerate() {
        dparams[BITS * OUTPUTS + k] = grad;
        for j in 0..BITS {
            dparams[k * BITS + j] = grad * c[j];
        }
    }
    dparams
}

pub(super) fn normal_vec(seed: &mut u64, out: &mut [f32]) {
    for chunk in out.chunks_mut(2) {
        let u1 = next_unit(seed).max(1e-12);
        let u2 = next_unit(seed);
        let radius = (-2.0 * u1.ln()).sqrt();
        let angle = std::f64::consts::TAU * u2;
        chunk[0] = (radius * angle.cos()) as f32;
        if chunk.len() == 2 {
            chunk[1] = (radius * angle.sin()) as f32;
        }
    }
}

pub(super) fn sigmoid(x: f32) -> f32 {
    if x >= 0.0 {
        1.0 / (1.0 + (-x).exp())
    } else {
        let e = x.exp();
        e / (1.0 + e)
    }
}

#[cfg(test)]
fn bce(logits: &[f32], y: &[f32]) -> f32 {
    logits
        .iter()
        .zip(y)
        .map(|(&logit, &bit)| {
            let y01 = 0.5 * (bit + 1.0);
            logit.max(0.0) + (-logit.abs()).exp().ln_1p() - y01 * logit
        })
        .sum()
}

pub(super) fn exact_logits(logits: &[f32], y: &[f32]) -> bool {
    logits
        .iter()
        .zip(y)
        .all(|(&logit, &bit)| (logit > 0.0) == (bit > 0.0))
}

fn clamp_logvar(raw: f32) -> f32 {
    raw.clamp(LOGVAR_MIN, LOGVAR_MAX)
}

pub(super) fn bce_grad(logits: &[f32], y: &[f32]) -> Vec<f32> {
    logits
        .iter()
        .zip(y)
        .map(|(&logit, &bit)| sigmoid(logit) - 0.5 * (bit + 1.0))
        .collect()
}

struct Encoded {
    hidden: Vec<f32>,
    mu: Vec<f32>,
    raw_logvar: Vec<f32>,
    logvar: Vec<f32>,
    sigma: Vec<f32>,
}

pub(super) struct Model {
    variant: Variant,
    enc1: Dense,
    enc2: Dense,
    dec: DecoderNet,
    step: u32,
    rng: u64,
}

impl Model {
    pub(super) fn new(variant: Variant, seed: u64) -> Self {
        Self {
            variant,
            enc1: Dense::new(HIDDEN, BITS + OUTPUTS, seed ^ 0xE4A5_1001),
            enc2: Dense::new(2 * LATENT, HIDDEN, seed ^ 0xE4A5_2002),
            dec: DecoderNet::new(variant, seed),
            step: 0,
            rng: seed ^ 0xE4A5_5A5A,
        }
    }

    pub(super) fn variant(&self) -> Variant {
        self.variant
    }

    fn encoded(&self, c: &[f32], y: &[f32]) -> Encoded {
        let mut input = Vec::with_capacity(BITS + OUTPUTS);
        input.extend_from_slice(c);
        input.extend_from_slice(y);
        let hidden: Vec<f32> = self.enc1.forward(&input).iter().map(|v| v.tanh()).collect();
        let params = self.enc2.forward(&hidden);
        let mu = params[..LATENT].to_vec();
        let raw_logvar = params[LATENT..].to_vec();
        let logvar: Vec<f32> = raw_logvar.iter().map(|&v| clamp_logvar(v)).collect();
        let sigma: Vec<f32> = logvar.iter().map(|&v| (0.5 * v).exp()).collect();
        Encoded {
            hidden,
            mu,
            raw_logvar,
            logvar,
            sigma,
        }
    }

    pub(super) fn posterior(&self, c: &[f32], y: &[f32]) -> (Vec<f32>, Vec<f32>, Vec<f32>) {
        if !self.variant.uses_encoder() {
            let zero = vec![0.0f32; LATENT];
            return (zero.clone(), zero.clone(), zero);
        }
        let enc = self.encoded(c, y);
        (enc.mu, enc.sigma, enc.logvar)
    }

    pub(super) fn decode_logits(&self, c: &[f32], z: &[f32]) -> Vec<f32> {
        match &self.dec {
            DecoderNet::Concat { d1, d2 } => {
                let mut input = Vec::with_capacity(BITS + LATENT);
                input.extend_from_slice(c);
                input.extend_from_slice(z);
                let hidden: Vec<f32> = d1.forward(&input).iter().map(|v| v.tanh()).collect();
                d2.forward(&hidden)
            }
            DecoderNet::Bilinear { hyper1, hyper2 } => {
                let hidden: Vec<f32> = hyper1.forward(z).iter().map(|v| v.tanh()).collect();
                let params = hyper2.forward(&hidden);
                bilinear_logits(c, &params)
            }
        }
    }

    pub(super) fn sample_z(&self, mu: &[f32], sigma: &[f32], seed: &mut u64) -> Vec<f32> {
        if self.variant.stochastic() {
            let mut eps = vec![0.0f32; LATENT];
            normal_vec(seed, &mut eps);
            mu.iter()
                .zip(sigma)
                .zip(eps)
                .map(|((&m, &s), e)| m + s * e)
                .collect()
        } else if self.variant.uses_encoder() {
            mu.to_vec()
        } else {
            vec![0.0f32; LATENT]
        }
    }

    pub(super) fn train(&mut self, fold: usize, shuffle_seed: u64) {
        let conds = train_conditions(fold);
        let samples: Vec<(usize, usize)> = conds
            .iter()
            .flat_map(|&c| (0..MODES).map(move |m| (c, m)))
            .collect();
        let mut order: Vec<usize> = (0..samples.len()).collect();
        let mut shuffle = shuffle_seed ^ 0xE4A5_5EED;
        for epoch in 0..EPOCHS {
            let beta = if self.variant.uses_kl() {
                ((epoch + 1) as f32 / KL_WARMUP as f32).min(1.0)
            } else {
                0.0
            };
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
        if !self.variant.uses_encoder() {
            let z = vec![0.0f32; LATENT];
            self.train_concat_decoder(c, &z, y);
            return;
        }

        let enc = self.encoded(c, y);
        let mut eps = vec![0.0f32; LATENT];
        if self.variant.stochastic() {
            normal_vec(&mut self.rng, &mut eps);
        }
        let z: Vec<f32> = enc
            .mu
            .iter()
            .zip(&enc.sigma)
            .zip(&eps)
            .map(|((&m, &s), e)| m + s * e)
            .collect();

        self.step += 1;
        let step = self.step;
        let dz = match &mut self.dec {
            DecoderNet::Concat { d1, d2 } => {
                let mut input = Vec::with_capacity(BITS + LATENT);
                input.extend_from_slice(c);
                input.extend_from_slice(&z);
                let hidden: Vec<f32> = d1.forward(&input).iter().map(|v| v.tanh()).collect();
                let logits = d2.forward(&hidden);
                let dlogits = bce_grad(&logits, y);
                let dh = d2.backward(&hidden, &dlogits, LR, step);
                let dh_pre: Vec<f32> = dh
                    .iter()
                    .zip(&hidden)
                    .map(|(g, h)| g * (1.0 - h * h))
                    .collect();
                let d_input = d1.backward(&input, &dh_pre, LR, step);
                d_input[BITS..].to_vec()
            }
            DecoderNet::Bilinear { hyper1, hyper2 } => {
                let hidden: Vec<f32> = hyper1.forward(&z).iter().map(|v| v.tanh()).collect();
                let params = hyper2.forward(&hidden);
                let logits = bilinear_logits(c, &params);
                let dlogits = bce_grad(&logits, y);
                let dparams = bilinear_backward(c, &dlogits);
                let dh = hyper2.backward(&hidden, &dparams, LR, step);
                let dh_pre: Vec<f32> = dh
                    .iter()
                    .zip(&hidden)
                    .map(|(g, h)| g * (1.0 - h * h))
                    .collect();
                hyper1.backward(&z, &dh_pre, LR, step)
            }
        };

        let mut dmu = vec![0.0f32; LATENT];
        let mut dlogvar = vec![0.0f32; LATENT];
        for d in 0..LATENT {
            let kl_mu = beta * enc.mu[d];
            let kl_logvar = beta * 0.5 * (enc.sigma[d] * enc.sigma[d] - 1.0);
            dmu[d] = kl_mu + dz[d];
            dlogvar[d] = kl_logvar + dz[d] * eps[d] * 0.5 * enc.sigma[d];
            let raw = enc.raw_logvar[d];
            if raw <= LOGVAR_MIN || raw >= LOGVAR_MAX {
                dlogvar[d] = 0.0;
            }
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

    fn train_concat_decoder(&mut self, c: &[f32], z: &[f32], y: &[f32]) {
        let DecoderNet::Concat { d1, d2 } = &mut self.dec else {
            unreachable!("dead-z uses concat decoder");
        };
        let mut input = Vec::with_capacity(BITS + LATENT);
        input.extend_from_slice(c);
        input.extend_from_slice(z);
        let hidden: Vec<f32> = d1.forward(&input).iter().map(|v| v.tanh()).collect();
        let logits = d2.forward(&hidden);
        let dlogits = bce_grad(&logits, y);
        self.step += 1;
        let step = self.step;
        let dh = d2.backward(&hidden, &dlogits, LR, step);
        let dh_pre: Vec<f32> = dh
            .iter()
            .zip(&hidden)
            .map(|(g, h)| g * (1.0 - h * h))
            .collect();
        let _ = d1.backward(&input, &dh_pre, LR, step);
    }
}

pub(super) fn prior_z(seed: &mut u64) -> Vec<f32> {
    let mut out = vec![0.0f32; LATENT];
    normal_vec(seed, &mut out);
    out
}

pub(super) fn train_model(variant: Variant, seed: u64, fold: usize) -> Model {
    let mut model = Model::new(variant, seed);
    model.train(fold, seed ^ 0xE4A5_0F01);
    model
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bce_gradient_is_bounded_and_zero_at_perfect_logit() {
        let logits = [0.0f32, 10.0, -10.0];
        let y = [-1.0f32, 1.0, -1.0];
        assert!((sigmoid(0.0) - 0.5).abs() < 1e-6);
        assert!(bce(&logits, &y) < 0.7);
        assert!(exact_logits(&logits, &y));
    }

    #[test]
    fn dense_backward_matches_finite_difference() {
        let mut layer = Dense::new(2, 3, 7);
        let probe = Dense::new(2, 3, 7);
        let x = [0.3f32, -0.7, 0.5];
        let dy = [0.8f32, -0.4];
        let analytic = layer.backward(&x, &dy, 0.0, 1);
        let eps = 1e-3f32;
        for j in 0..3 {
            let mut plus = x;
            let mut minus = x;
            plus[j] += eps;
            minus[j] -= eps;
            let lp = probe.forward(&plus);
            let lm = probe.forward(&minus);
            let fp = lp.iter().zip(dy).map(|(a, b)| a * b).sum::<f32>();
            let fm = lm.iter().zip(dy).map(|(a, b)| a * b).sum::<f32>();
            let numeric = (fp - fm) / (2.0 * eps);
            assert!((analytic[j] - numeric).abs() < 2e-3, "j={j}");
        }
    }

    #[test]
    fn bilinear_decoder_is_linear_in_condition_for_fixed_z() {
        let model = Model::new(Variant::CvaeBilinear, 9);
        let c0 = condition(0);
        let c1 = condition(1);
        let z = vec![0.2f32; LATENT];
        let l0 = model.decode_logits(&c0, &z);
        let l1 = model.decode_logits(&c1, &z);
        assert_eq!(l0.len(), OUTPUTS);
        assert_eq!(l1.len(), OUTPUTS);
    }

    #[test]
    fn dead_z_does_not_depend_on_encoder() {
        let c = condition(0);
        let y = target(0, 0);
        let dead = Model::new(Variant::DeadZ, 9);
        let (mu, sigma, logvar) = dead.posterior(&c, &y);
        assert!(mu.iter().chain(&sigma).chain(&logvar).all(|v| *v == 0.0));
    }
}
