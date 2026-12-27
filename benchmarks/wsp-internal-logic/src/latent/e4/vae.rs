//! E4.5 条件 VAE toy；E4.6 扫 KL 权重/先验；E4.7 混合 latent；E4.8 先验缺口归因；E4.12 非线性条件残差先验；E4.13 三次非线性任务下的条件先验；E4.14 三次特征选择与全三次特征秩亏对照；E4.15 四个三次单项式目标的 fold 别名与嵌套选择审计；E4.16 fold 划分敏感性审计（解除 Cubic123 的陪集别名）；E4.17 折划分随机化、inner 并列归因与 p2 epoch 诊断；E4.18 多非线性项目标上的特征选择；E4.19 四非线性输出位特征选择、联合子集选择与嵌套 LOCO 审计；E4.20 随机划分别名折上的模型验证。
mod data; mod e46; mod e47; mod e48; mod e49; mod e410; mod e411; mod e412; mod e413; mod e414; mod e415; mod e416; mod e417; mod e418; mod e419; mod e420; mod net;
use data::{
    CONDITIONS, FOLDS, MODES, OUTPUTS, SEEDS, Variant, code_of_logits, condition, target,
    target_codes, train_conditions,
};
use net::{LATENT, Model, exact_logits, prior_z, train_model};

const SAMPLE_DRAWS: usize = 4;
const PRIOR_SAMPLES: usize = 64;
const ACTIVE_KL: f64 = 0.01;
const T_CRIT_DF15: f64 = 2.131;

#[derive(Clone, Copy, Default)]
struct Metrics {
    recon_seen: f64,
    recon_held: f64,
    sample_seen: f64,
    sample_held: f64,
    swap_seen: f64,
    swap_held: f64,
    probe_seen: f64,
    probe_held: f64,
    prior_valid: f64,
    prior_modes: f64,
    kl: f64,
    active_dims: f64,
    sigma: f64,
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
    let draws = if model.variant().stochastic() {
        SAMPLE_DRAWS
    } else {
        1
    };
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
            for _ in 0..draws {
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
        for m in 0..MODES {
            let src_c = condition(c_src);
            let src_y = target(c_src, m);
            let (src_mu, _, _) = model.posterior(&src_c, &src_y);
            for c_dst in 0..CONDITIONS {
                if c_dst == c_src {
                    continue;
                }
                let dst_c = condition(c_dst);
                let dst_y = target(c_dst, m);
                let ok = exact_logits(&model.decode_logits(&dst_c, &src_mu), &dst_y);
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

    let (mut probe_seen, mut probe_seen_total, mut probe_held, mut probe_held_total) = (0, 0, 0, 0);
    if model.variant().uses_encoder() {
        let mut centroids = vec![vec![0.0f32; LATENT]; MODES];
        for &c in &train {
            let cv = condition(c);
            for m in 0..MODES {
                let (mu, _, _) = model.posterior(&cv, &target(c, m));
                for d in 0..LATENT {
                    centroids[m][d] += mu[d] / train.len() as f32;
                }
            }
        }
        for c in 0..CONDITIONS {
            let cv = condition(c);
            for m in 0..MODES {
                let (mu, _, _) = model.posterior(&cv, &target(c, m));
                let mut best = (usize::MAX, f32::MAX);
                for (k, centroid) in centroids.iter().enumerate() {
                    let dist: f32 = mu
                        .iter()
                        .zip(centroid)
                        .map(|(a, b)| (a - b) * (a - b))
                        .sum();
                    if dist < best.1 {
                        best = (k, dist);
                    }
                }
                if held.contains(&c) {
                    probe_held_total += 1;
                    probe_held += usize::from(best.0 == m);
                } else {
                    probe_seen_total += 1;
                    probe_seen += usize::from(best.0 == m);
                }
            }
        }
    }

    let (mut prior_valid, mut prior_total, mut prior_modes) = (0usize, 0usize, 0usize);
    for &c in &held {
        let cv = condition(c);
        let codes = target_codes(c);
        let mut hit = [false; MODES];
        for _ in 0..PRIOR_SAMPLES {
            let z = prior_z(&mut eval_seed);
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
    let mut active_dims = 0.0f64;
    if model.variant().uses_kl() {
        let mut dims = [0.0f64; LATENT];
        for &c in &train {
            let cv = condition(c);
            for m in 0..MODES {
                let (mu, sigma, logvar) = model.posterior(&cv, &target(c, m));
                for d in 0..LATENT {
                    let kl = 0.5 * (mu[d] * mu[d] + sigma[d] * sigma[d] - 1.0 - logvar[d]);
                    dims[d] += f64::from(kl);
                    kl_total += f64::from(kl);
                    sigma_total += f64::from(sigma[d]);
                }
                kl_n += 1;
            }
        }
        active_dims = dims
            .iter()
            .filter(|&&v| v / kl_n.max(1) as f64 > ACTIVE_KL)
            .count() as f64;
    }

    Metrics {
        recon_seen: exact_frac(mean_seen, total_seen),
        recon_held: exact_frac(mean_held, total_held),
        sample_seen: exact_frac(sample_seen, sample_seen_total),
        sample_held: exact_frac(sample_held, sample_held_total),
        swap_seen: exact_frac(swap_seen, swap_seen_total),
        swap_held: exact_frac(swap_held, swap_held_total),
        probe_seen: exact_frac(probe_seen, probe_seen_total),
        probe_held: exact_frac(probe_held, probe_held_total),
        prior_valid: exact_frac(prior_valid, prior_total),
        prior_modes: prior_modes as f64 / held.len().max(1) as f64,
        kl: if kl_n > 0 {
            kl_total / kl_n as f64
        } else {
            0.0
        },
        active_dims,
        sigma: if kl_n > 0 {
            sigma_total / (kl_n * LATENT) as f64
        } else {
            0.0
        },
    }
}

fn field_mean(rows: &[Metrics], f: fn(&Metrics) -> f64) -> f64 {
    let values: Vec<f64> = rows.iter().map(f).collect();
    mean(&values)
}

impl Metrics {
    fn mean_of(rows: &[Metrics]) -> Self {
        Self {
            recon_seen: field_mean(rows, |m| m.recon_seen),
            recon_held: field_mean(rows, |m| m.recon_held),
            sample_seen: field_mean(rows, |m| m.sample_seen),
            sample_held: field_mean(rows, |m| m.sample_held),
            swap_seen: field_mean(rows, |m| m.swap_seen),
            swap_held: field_mean(rows, |m| m.swap_held),
            probe_seen: field_mean(rows, |m| m.probe_seen),
            probe_held: field_mean(rows, |m| m.probe_held),
            prior_valid: field_mean(rows, |m| m.prior_valid),
            prior_modes: field_mean(rows, |m| m.prior_modes),
            kl: field_mean(rows, |m| m.kl),
            active_dims: field_mean(rows, |m| m.active_dims),
            sigma: field_mean(rows, |m| m.sigma),
        }
    }
}

fn ci_text(rows: &[Metrics], f: fn(&Metrics) -> f64) -> String {
    let values: Vec<f64> = rows.iter().map(f).collect();
    let (m, lo, hi) = ci95(&values);
    format!("{m:.3} [{lo:.3},{hi:.3}]")
}

fn print_summary(variant: Variant, rows: &[Metrics]) {
    let m = Metrics::mean_of(rows);
    println!(
        "  {}: recon_seen={:.3} recon_held={:.3} sample_seen={:.3} sample_held={:.3} swap_seen={:.3} swap_held={:.3} probe_seen={:.3} probe_held={:.3} prior_valid={:.3} prior_modes={:.2}/{} kl={:.3} active_dims={:.2}/{} sigma={:.3}",
        variant.name(),
        m.recon_seen,
        m.recon_held,
        m.sample_seen,
        m.sample_held,
        m.swap_seen,
        m.swap_held,
        m.probe_seen,
        m.probe_held,
        m.prior_valid,
        m.prior_modes,
        MODES,
        m.kl,
        m.active_dims,
        LATENT,
        m.sigma,
    );
    println!(
        "    {} ci95: recon_held={} sample_held={} swap_held={} probe_held={} prior_valid={} kl={}",
        variant.name(),
        ci_text(rows, |x| x.recon_held),
        ci_text(rows, |x| x.sample_held),
        ci_text(rows, |x| x.swap_held),
        ci_text(rows, |x| x.probe_held),
        ci_text(rows, |x| x.prior_valid),
        ci_text(rows, |x| x.kl),
    );
}

/// 运行 E4.5：4 fold × 4 seed × 5 变体。
pub fn run() {
    let total = FOLDS.len() * SEEDS;
    println!(
        "E4 stochastic conditional VAE (16 conditions x 8 modes x {} bits, 4 folds x {} seeds = {total} models/variant; 95% model t-CI)",
        OUTPUTS, SEEDS
    );
    for variant in [
        Variant::Cvae,
        Variant::CvaeBilinear,
        Variant::Ae,
        Variant::AeBilinear,
        Variant::DeadZ,
    ] {
        let mut rows = Vec::with_capacity(total);
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let model_seed = 0xE4A5_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 4099 + 37);
                let model = train_model(variant, model_seed, fold);
                rows.push(evaluate(&model, fold, model_seed));
            }
        }
        print_summary(variant, &rows);
    }
    e46::run(); e47::run(); e48::run(); e49::run(); e410::run(); e411::run(); e412::run(); e413::run(); e414::run(); e415::run(); e416::run(); e417::run(); e418::run(); e419::run(); e420::run();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ci95_brackets_mean_and_shrinks_with_samples() {
        let small = ci95(&[0.0, 1.0]);
        let big = ci95(&[0.0, 1.0, 0.5, 0.5, 0.0, 1.0, 0.5, 0.5]);
        assert!(small.1 <= small.0 && small.0 <= small.2);
        assert!(big.2 - big.1 < small.2 - small.1);
    }

    #[test]
    fn metrics_aggregate_uses_field_mean() {
        let a = Metrics {
            recon_held: 0.25,
            ..Metrics::default()
        };
        let b = Metrics {
            recon_held: 0.75,
            ..Metrics::default()
        };
        let m = Metrics::mean_of(&[a, b]);
        assert!((m.recon_held - 0.5).abs() < 1e-12);
    }
}
