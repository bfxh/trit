use super::*;

const T_CRIT_DF15: f64 = 2.131;

#[derive(Clone, Copy, Default)]
#[allow(dead_code)]
pub(super) struct Metrics {
    pub(super) recon_seen: f64,
    pub(super) recon_held: f64,
    pub(super) sample_held: f64,
    pub(super) swap_held: f64,
    pub(super) probe_held: f64,
    pub(super) prior_valid: f64,
    pub(super) prior_modes: f64,
    pub(super) code_prior_res: f64,
    pub(super) code_prior_cond: f64,
    pub(super) uniform_resmean: f64,
    pub(super) uniform_resmean_cond: f64,
    pub(super) codes_used: f64,
    pub(super) kl: f64,
    pub(super) kl_mode: f64,
    pub(super) kl_res: f64,
    pub(super) active_res: f64,
    pub(super) sigma_res: f64,
    pub(super) res_gain: f64,
}

fn exact_frac(ok: usize, total: usize) -> f64 {
    if total == 0 {
        0.0
    } else {
        ok as f64 / total as f64
    }
}

pub(super) fn evaluate(model: &Model, fold: usize, seed: u64) -> Metrics {
    let held = FOLDS[fold];
    let train = train_conditions(fold);
    let task = model.cfg.task;
    let mut eval_seed = 0xE4A9_E7A1 ^ ((fold as u64) << 20) ^ seed;
    let mut diag_seed = 0xE4A9_D1A6 ^ ((fold as u64) << 20) ^ seed;
    let (mut mean_seen, mut total_seen) = (0, 0);
    let (mut mean_held, mut total_held) = (0, 0);
    let (mut sample_held, mut sample_total) = (0, 0);
    let (mut code_prior_ok, mut code_prior_cond_ok, mut code_prior_total) = (0, 0, 0);
    let (mut uniform_ok, mut uniform_cond_ok, mut uniform_total) = (0, 0, 0);
    let mut used_codes = [false; MODES];
    for c in 0..CONDITIONS {
        let cv = condition(c);
        let is_held = held.contains(&c);
        let valid_set = codes_for(task, c);
        for m in 0..MODES {
            let y = target_for(task, c, m);
            let p = model.posterior(&cv, &y);
            let code = argmax(&p.mode_probs);
            let ok = exact_logits(&model.decode_posterior_mean(&cv, &p), &y);
            if is_held {
                used_codes[code] = true;
                total_held += 1;
                mean_held += usize::from(ok);
            } else {
                total_seen += 1;
                mean_seen += usize::from(ok);
            }
            for _ in 0..4 {
                if is_held {
                    let (k, r) = model.sample_latent(&p, &mut eval_seed);
                    sample_total += 1;
                    sample_held += usize::from(exact_logits(&model.decode_logits(&cv, k, &r), &y));
                } else {
                    let mut dummy = 0u64;
                    let _ = model.sample_latent(&p, &mut dummy);
                }
            }
            if is_held {
                let pm = model.prior_mean_for(&cv, code);
                for _ in 0..PRIOR_DRAWS {
                    let mut eps = vec![0.0f32; model.cfg.residual];
                    if !eps.is_empty() {
                        normal_vec(&mut diag_seed, &mut eps);
                    }
                    let r: Vec<f32> = pm.iter().zip(&eps).map(|(a, b)| a + b).collect();
                    let logits = model.decode_logits(&cv, code, &r);
                    code_prior_ok += usize::from(exact_logits(&logits, &y));
                    code_prior_cond_ok += usize::from(valid_set.contains(&code_of_logits(&logits)));
                    code_prior_total += 1;
                }
                for _ in 0..PRIOR_DRAWS {
                    let k = ((next_unit(&mut diag_seed) * MODES as f64) as usize).min(MODES - 1);
                    let logits = model.decode_logits(&cv, k, &p.mu_r);
                    uniform_ok += usize::from(exact_logits(&logits, &y));
                    uniform_cond_ok += usize::from(valid_set.contains(&code_of_logits(&logits)));
                    uniform_total += 1;
                }
            }
        }
    }

    let (mut swap_held, mut swap_total) = (0, 0);
    for &c_src in &train {
        let src_c = condition(c_src);
        for m in 0..MODES {
            let p = model.posterior(&src_c, &target_for(task, c_src, m));
            let k = argmax(&p.mode_probs);
            for c_dst in 0..CONDITIONS {
                if c_dst == c_src {
                    continue;
                }
                let dst_c = condition(c_dst);
                let dst_y = target_for(task, c_dst, m);
                if held.contains(&c_dst) {
                    swap_total += 1;
                    swap_held += usize::from(exact_logits(
                        &model.decode_logits(&dst_c, k, &p.mu_r),
                        &dst_y,
                    ));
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
                let p = model.posterior(&cv, &target_for(task, c, m));
                for d in 0..r_dim {
                    centroids[m][d] += p.mu_r[d] / train.len() as f32;
                }
            }
        }
        for &c in &held {
            let cv = condition(c);
            for m in 0..MODES {
                let p = model.posterior(&cv, &target_for(task, c, m));
                let mut best = (usize::MAX, f32::MAX);
                for (k, centroid) in centroids.iter().enumerate() {
                    let dist: f32 = p
                        .mu_r
                        .iter()
                        .zip(centroid)
                        .map(|(a, b)| (a - b) * (a - b))
                        .sum();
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
        let codes = codes_for(task, c);
        let mut hit = [false; MODES];
        for _ in 0..PRIOR_SAMPLES {
            let mode = ((next_unit(&mut eval_seed) * MODES as f64) as usize).min(MODES - 1);
            let pm = model.prior_mean_for(&cv, mode);
            let mut eps = vec![0.0f32; model.cfg.residual];
            if !eps.is_empty() {
                normal_vec(&mut eval_seed, &mut eps);
            }
            let r: Vec<f32> = pm.iter().zip(&eps).map(|(a, b)| a + b).collect();
            let code = code_of_logits(&model.decode_logits(&cv, mode, &r));
            if let Some(pos) = codes.iter().position(|&v| v == code) {
                prior_valid += 1;
                hit[pos] = true;
            }
        }
        prior_total += PRIOR_SAMPLES;
        prior_modes += hit.iter().filter(|&&v| v).count();
    }

    let mut kl_total = 0.0f64;
    let mut kl_mode_total = 0.0f64;
    let mut kl_res_total = 0.0f64;
    let mut sigma_res_total = 0.0f64;
    let mut kl_n = 0usize;
    let mut dims = vec![0.0f64; model.cfg.residual];
    for &c in &train {
        let cv = condition(c);
        for m in 0..MODES {
            let p = model.posterior(&cv, &target_for(task, c, m));
            let kl_m = f64::from(categorical_kl(&p.mode_probs));
            let prior_pair = model.prior_values(&cv);
            let (kl_dims, _) = residual_kl_dims(
                &p.mu_r,
                &p.logvar_r,
                &p.mode_probs,
                &prior_pair,
                model.cfg.residual,
            );
            let mut kl_r = 0.0f64;
            for d in 0..model.cfg.residual {
                kl_r += f64::from(kl_dims[d]);
                dims[d] += f64::from(kl_dims[d]);
                sigma_res_total += f64::from(p.sigma_r[d]);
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
    let res_gain = if model.res_w.is_empty() {
        0.0
    } else {
        model.res_w.iter().map(|v| f64::from(v.abs())).sum::<f64>() / model.res_w.len() as f64
    };
    Metrics {
        recon_seen: exact_frac(mean_seen, total_seen),
        recon_held: exact_frac(mean_held, total_held),
        sample_held: exact_frac(sample_held, sample_total),
        swap_held: exact_frac(swap_held, swap_total),
        probe_held: exact_frac(probe_held, probe_total),
        prior_valid: exact_frac(prior_valid, prior_total),
        prior_modes: prior_modes as f64 / held.len().max(1) as f64,
        code_prior_res: exact_frac(code_prior_ok, code_prior_total),
        code_prior_cond: exact_frac(code_prior_cond_ok, code_prior_total),
        uniform_resmean: exact_frac(uniform_ok, uniform_total),
        uniform_resmean_cond: exact_frac(uniform_cond_ok, uniform_total),
        codes_used: used_codes.iter().filter(|&&v| v).count() as f64,
        kl: kl_total / kl_n.max(1) as f64,
        kl_mode: kl_mode_total / kl_n.max(1) as f64,
        kl_res: kl_res_total / kl_n.max(1) as f64,
        active_res,
        sigma_res,
        res_gain,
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
    for &(family, fresh) in &[("dev", false), ("fresh", true)] {
        println!(
            "E4.10 nonlinear/fresh-seed extrapolation [{family}]: 16 conditions x 8 modes x {OUTPUTS} bits, 4 folds x {SEEDS} seeds = {total} models/variant; 95% model t-CI"
        );
        let mut all: Vec<(&'static str, Vec<Metrics>)> = Vec::new();
        for &cfg in CONFIGS {
            let mut rows = Vec::with_capacity(total);
            for fold in 0..FOLDS.len() {
                for seed in 0..SEEDS {
                    let model_seed = if fresh {
                        0xE4AA_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 7919 + 101)
                    } else {
                        0xE4A9_0000 ^ ((fold as u64) << 16) ^ ((seed as u64) * 4099 + 37)
                    };
                    let mut model = Model::new(cfg, model_seed);
                    model.train(fold, model_seed ^ 0xE4A9_0F01);
                    rows.push(evaluate(&model, fold, model_seed));
                }
            }
            println!(
                "  {}: task={:?} features={:?} residual={} prior={:?} denoise={:.1} bits_aux={:.1} recon_seen={:.3} recon_held={:.3} sample_held={:.3} swap_held={:.3} probe_held={:.3} prior_valid={:.3} prior_modes={:.2}/8 code_prior_res={:.3} code_prior_cond={:.3} uniform_resmean={:.3} uniform_resmean_cond={:.3} codes_used={:.1}/8 kl={:.3} kl_mode={:.3} kl_res={:.3} active_res={:.2}/{} sigma_res={:.3} res_gain={:.3}",
                cfg.name,
                cfg.task,
                cfg.features,
                cfg.residual,
                cfg.prior,
                cfg.denoise,
                cfg.bits_aux,
                field_mean(&rows, |m| m.recon_seen),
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
                "    {} ci95: recon_seen={} recon_held={} sample_held={} swap_held={} prior_valid={} code_prior_cond={} uniform_resmean_cond={}",
                cfg.name,
                field_ci(&rows, |m| m.recon_seen),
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
            .find(|(name, _)| *name == "affine-raw-p0")
            .map(|(_, rows)| rows.clone())
            .expect("affine-raw-p0 reference");
        for (name, rows) in &all {
            if *name == "affine-raw-p0" {
                continue;
            }
            println!(
                "    delta_vs_affine_raw_p0 [{family}] {name}: recon_seen={} recon_held={} sample_held={} swap_held={} prior_valid={} code_prior_cond={}",
                delta_ci(rows, &base, |m| m.recon_seen),
                delta_ci(rows, &base, |m| m.recon_held),
                delta_ci(rows, &base, |m| m.sample_held),
                delta_ci(rows, &base, |m| m.swap_held),
                delta_ci(rows, &base, |m| m.prior_valid),
                delta_ci(rows, &base, |m| m.code_prior_cond),
            );
        }
    }
}
