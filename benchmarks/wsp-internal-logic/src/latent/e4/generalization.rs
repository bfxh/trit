//! E4 未见条件泛化：同一 6 训练条件 / 2 held-out 条件下，对比拼接 MLP 与
//! 显式 `c×onehot(z)` 双线性三值生成器；跨 seed 与 held-out 折交叉验证。

use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;

use super::{Trainable, condition, input_of, target};
use crate::latent::util::{next_unit, uniform};

const FOLDS: [[usize; 2]; 4] = [[2, 5], [0, 7], [1, 6], [3, 4]];
const SEEDS: usize = 4;

fn samples_for_fold(held: &[usize; 2]) -> Vec<(usize, usize, [f32; 2])> {
    let mut samples = Vec::new();
    for c in 0..8usize {
        if held.contains(&c) {
            continue;
        }
        for z in 0..9usize {
            let t = target(c, z);
            samples.push((c, z, [f32::from(t[0]), f32::from(t[1])]));
        }
    }
    samples
}

#[derive(Default, Clone, Copy)]
struct Metrics {
    train_exact: usize,
    train_total: usize,
    held_exact: usize,
    held_total: usize,
    held_swap: usize,
    held_swap_total: usize,
    held_cmi: f64,
}

fn outputs_for<F: Fn(usize, usize) -> Vec<f32>>(logits: F) -> Vec<Vec<usize>> {
    let mut out = vec![vec![0usize; 9]; 8];
    for c in 0..8usize {
        for z in 0..9usize {
            let raw = logits(c, z);
            let a = if raw[0] > 0.0 { 2 } else { 0 };
            let b = if raw[1] > 0.0 { 2 } else { 0 };
            out[c][z] = a * 3 + b;
        }
    }
    out
}

fn score(outputs: &[Vec<usize>], held: &[usize; 2]) -> Metrics {
    let mut m = Metrics {
        train_total: 54,
        held_total: 18,
        ..Metrics::default()
    };
    for c in 0..8usize {
        for z in 0..9usize {
            let t = target(c, z);
            let pred_a = outputs[c][z] / 3;
            let pred_b = outputs[c][z] % 3;
            let t_a = (t[0] + 1) as usize;
            let t_b = (t[1] + 1) as usize;
            if pred_a == t_a && pred_b == t_b {
                if held.contains(&c) {
                    m.held_exact += 1;
                } else {
                    m.train_exact += 1;
                }
            }
        }
    }
    let held_rows: Vec<Vec<usize>> = held.iter().map(|&c| outputs[c].clone()).collect();
    m.held_cmi = super::cond_mutual_info(&held_rows);
    for &c in held {
        for a in 0..9 {
            for b in (a + 1)..9 {
                m.held_swap_total += 1;
                if outputs[c][a] != outputs[c][b] {
                    m.held_swap += 1;
                }
            }
        }
    }
    m
}

fn concat_model(seed: u64, held: &[usize; 2]) -> Trainable {
    let mut model = Trainable::new(seed);
    let samples = samples_for_fold(held);
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0x5EED_2026;
    for _ in 0..600 {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z, target) = samples[idx];
            let x = input_of(c, z, true);
            model.train_step(&x, &target);
        }
    }
    model
}

fn eval_concat(model: &Trainable, held: &[usize; 2]) -> Metrics {
    let outputs = outputs_for(|c, z| model.output_logits(&input_of(c, z, true)));
    score(&outputs, held)
}

const BILINEAR_IN: usize = 3 * 9;
const BILINEAR_INIT_SCALE: f32 = 0.25;

fn bilinear_features(c: usize, z: usize, use_z: bool) -> Vec<f32> {
    let cb = condition(c);
    let code = if use_z { z } else { 0 };
    let mut out = vec![0.0f32; BILINEAR_IN];
    for (i, &ci) in cb.iter().enumerate() {
        out[i * 9 + code] = f32::from(ci);
    }
    out
}

struct Bilinear {
    layer: TernaryLinear,
    latent_opt: Adam,
    scale_opt: Adam,
}

impl Bilinear {
    fn new(seed: u64) -> Self {
        let mut s = seed ^ 0xE4B1_2026;
        let layer = TernaryLinear::new(
            2,
            BILINEAR_IN,
            |_, _| uniform(&mut s) as f32,
            Ste::Identity,
            0.002,
            BILINEAR_INIT_SCALE,
        );
        Self {
            layer,
            latent_opt: Adam::new(2 * BILINEAR_IN, 0.002),
            scale_opt: Adam::new(2, 0.01),
        }
    }

    fn train_step(&mut self, x: &[f32], target: &[f32]) {
        let y = self.layer.forward(x);
        let dy: Vec<f32> = y.iter().zip(target).map(|(y, t)| y - t).collect();
        let _ =
            self.layer
                .train_step_with_grad_adam(x, &dy, &mut self.latent_opt, &mut self.scale_opt);
    }

    fn logits(&self, x: &[f32]) -> Vec<f32> {
        self.layer.forward(x)
    }
}

fn bilinear_model(seed: u64, held: &[usize; 2], use_z: bool) -> Bilinear {
    let mut model = Bilinear::new(seed);
    let samples = samples_for_fold(held);
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0xB111_2026;
    for _ in 0..1200 {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z, target) = samples[idx];
            let x = bilinear_features(c, z, use_z);
            model.train_step(&x, &target);
        }
    }
    model
}

fn eval_bilinear(model: &Bilinear, held: &[usize; 2], use_z: bool) -> Metrics {
    let outputs = outputs_for(|c, z| model.logits(&bilinear_features(c, z, use_z)));
    score(&outputs, held)
}

fn pct(a: f64, b: f64) -> f64 {
    if b > 0.0 { a / b } else { 0.0 }
}

pub fn run() {
    let mut concat_held = 0.0f64;
    let mut concat_swap = 0.0f64;
    let mut concat_cmi = 0.0f64;
    let mut concat_train = 0.0f64;
    let mut bil_held = 0.0f64;
    let mut bil_swap = 0.0f64;
    let mut bil_cmi = 0.0f64;
    let mut bil_train = 0.0f64;
    let mut bil_dead_held = 0.0f64;
    let mut bil_dead_swap = 0.0f64;
    let mut bil_dead_cmi = 0.0f64;
    let mut count = 0usize;

    for (fi, held) in FOLDS.iter().enumerate() {
        let mut fold_concat_exact = 0usize;
        let mut fold_concat_swap = 0usize;
        let mut fold_concat_train = 0usize;
        let mut fold_bil_exact = 0usize;
        let mut fold_bil_swap = 0usize;
        let mut fold_bil_train = 0usize;
        for seed_i in 0..SEEDS {
            let seed = 0xE4F0_u64 + fi as u64 * 97 + seed_i as u64 * 4099;
            let c = concat_model(seed, held);
            let m = eval_concat(&c, held);
            concat_held += pct(m.held_exact as f64, m.held_total as f64);
            concat_swap += pct(m.held_swap as f64, m.held_swap_total as f64);
            concat_cmi += m.held_cmi;
            concat_train += pct(m.train_exact as f64, m.train_total as f64);
            fold_concat_exact += m.held_exact;
            fold_concat_swap += m.held_swap;
            fold_concat_train += m.train_exact;

            let b = bilinear_model(seed, held, true);
            let mb = eval_bilinear(&b, held, true);
            bil_held += pct(mb.held_exact as f64, mb.held_total as f64);
            bil_swap += pct(mb.held_swap as f64, mb.held_swap_total as f64);
            bil_cmi += mb.held_cmi;
            bil_train += pct(mb.train_exact as f64, mb.train_total as f64);
            fold_bil_exact += mb.held_exact;
            fold_bil_swap += mb.held_swap;
            fold_bil_train += mb.train_exact;

            let bd = bilinear_model(seed, held, false);
            let mbd = eval_bilinear(&bd, held, false);
            bil_dead_held += pct(mbd.held_exact as f64, mbd.held_total as f64);
            bil_dead_swap += pct(mbd.held_swap as f64, mbd.held_swap_total as f64);
            bil_dead_cmi += mbd.held_cmi;
            count += 1;
        }
        println!(
            "  fold{} held={:?}: concat held={}/{} swap={}/{} train={}/{} | bilinear held={}/{} swap={}/{} train={}/{}",
            fi,
            held,
            fold_concat_exact,
            SEEDS * 18,
            fold_concat_swap,
            SEEDS * 72,
            fold_concat_train,
            SEEDS * 54,
            fold_bil_exact,
            SEEDS * 18,
            fold_bil_swap,
            SEEDS * 72,
            fold_bil_train,
            SEEDS * 54
        );
    }
    let n = count as f64;
    println!(
        "E4 generalization sweep ({} folds x {} seeds = {} models):",
        FOLDS.len(),
        SEEDS,
        count
    );
    println!(
        "  concat: train={:.3} held={:.3} held_swap={:.3} held_I={:.3} bits",
        concat_train / n,
        concat_held / n,
        concat_swap / n,
        concat_cmi / n
    );
    println!(
        "  bilinear: train={:.3} held={:.3} held_swap={:.3} held_I={:.3} bits",
        bil_train / n,
        bil_held / n,
        bil_swap / n,
        bil_cmi / n
    );
    println!(
        "  bilinear dead-z(对照): held={:.3} held_swap={:.3} held_I={:.3} bits",
        bil_dead_held / n,
        bil_dead_swap / n,
        bil_dead_cmi / n
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn folds_hold_out_complementary_conditions() {
        for held in FOLDS {
            let a = condition(held[0]);
            let b = condition(held[1]);
            for i in 0..3 {
                assert_eq!(a[i], -b[i]);
            }
        }
    }

    #[test]
    fn fold_one_targets_are_z_degenerate() {
        for c in [0usize, 7] {
            for z in 1..9 {
                assert_eq!(target(c, z), target(c, 0));
            }
        }
    }

    #[test]
    fn bilinear_features_are_one_hot_in_z() {
        for z in 0..9 {
            let f = bilinear_features(3, z, true);
            let active: Vec<usize> = (0..BILINEAR_IN).filter(|&i| f[i] != 0.0).collect();
            assert_eq!(active.len(), 3);
            assert!(active.iter().all(|i| i % 9 == z));
        }
    }
}
