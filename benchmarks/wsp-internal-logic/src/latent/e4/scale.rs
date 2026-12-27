//! E4 规模与低秩交互外推：16 条件 × 27 码 × 3 输出。
//! 对比拼接 MLP、显式 `c×onehot(z)` 双线性、以及从原始 c/z 学低秩因子分解的三值模型。

use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;

use crate::latent::util::{next_unit, uniform};

mod metrics;
use metrics::{Acc, score};

const BITS: usize = 4;
const CONDITIONS: usize = 1 << BITS;
const Z_COUNT: usize = 27;
const OUTPUTS: usize = 3;
const DIGITS: usize = 3;
const FOLDS: [[usize; 4]; 4] = [[0, 15, 1, 14], [2, 13, 3, 12], [4, 11, 5, 10], [6, 9, 7, 8]];
const SEEDS: usize = 4;
const CONCAT_RAW_HIDDEN: usize = 128;
const CONCAT_RAW_EPOCHS: usize = 300;
const CONCAT_HIDDEN: usize = 256;
const CONCAT_EPOCHS: usize = 450;
const CONCAT_LATENT_LR: f32 = 0.002;
const CONCAT_SCALE_LR: f32 = 0.0002;
const BILINEAR_EPOCHS: usize = 800;
const FACTOR_EPOCHS: usize = 400;

fn condition(index: usize) -> [i8; BITS] {
    let mut out = [-1i8; BITS];
    for (bit, value) in out.iter_mut().enumerate() {
        *value = if (index >> bit) & 1 == 1 { 1 } else { -1 };
    }
    out
}

fn z_digits(z: usize) -> [usize; DIGITS] {
    [z % 3, (z / 3) % 3, z / 9]
}

fn selectors(z: usize) -> [usize; OUTPUTS] {
    let d = z_digits(z);
    // 2x2 系数矩阵模 4 可逆，27 个三元数字映成 27 个不同 selector 三元组；
    // 每个输出位都覆盖全部 4 个条件位（单输出 selector 矩阵秩为 4）。
    [(d[1] + d[2]) % 4, (d[1] + 2 * d[2]) % 4, (d[0] + d[2]) % 4]
}

fn target(c: usize, z: usize) -> [i8; OUTPUTS] {
    let cb = condition(c);
    let s = selectors(z);
    [cb[s[0]], cb[s[1]], cb[s[2]]]
}

fn code_of(logits: &[f32]) -> usize {
    let mut code = 0usize;
    for (k, value) in logits.iter().enumerate() {
        if *value > 0.0 {
            code |= 1 << k;
        }
    }
    code
}

fn target_code(c: usize, z: usize) -> usize {
    let t = target(c, z);
    let mut code = 0usize;
    for (k, value) in t.iter().enumerate() {
        if *value > 0 {
            code |= 1 << k;
        }
    }
    code
}

fn is_uniform(c: usize) -> bool {
    let cb = condition(c);
    cb.iter().all(|&v| v == cb[0])
}

fn concat_input(c: usize, z: usize) -> Vec<f32> {
    let cb = condition(c);
    let zd = z_digits(z);
    let mut out = Vec::with_capacity(BITS + DIGITS + 1);
    out.extend(cb.iter().map(|&v| f32::from(v)));
    for &d in &zd {
        out.push(d as f32 - 1.0);
    }
    out.push(1.0);
    out
}

fn concat_onehot_input(c: usize, z: usize) -> Vec<f32> {
    let cb = condition(c);
    let mut out = Vec::with_capacity(BITS + Z_COUNT + 1);
    out.extend(cb.iter().map(|&v| f32::from(v)));
    out.extend((0..Z_COUNT).map(|i| if i == z { 1.0 } else { 0.0 }));
    out.push(1.0);
    out
}

fn bilinear_features(c: usize, z: usize, use_z: bool) -> Vec<f32> {
    let cb = condition(c);
    let code = if use_z { z } else { 0 };
    let mut out = vec![0.0f32; BITS * Z_COUNT];
    for (i, &ci) in cb.iter().enumerate() {
        out[i * Z_COUNT + code] = f32::from(ci);
    }
    out
}

fn onehot(z: usize) -> Vec<f32> {
    let mut out = vec![0.0f32; Z_COUNT];
    out[z] = 1.0;
    out
}

fn c_vec(c: usize) -> Vec<f32> {
    condition(c).iter().map(|&v| f32::from(v)).collect()
}

struct Tables {
    c: Vec<Vec<f32>>,
    z: Vec<Vec<f32>>,
    concat_raw: Vec<Vec<Vec<f32>>>,
    concat_onehot: Vec<Vec<Vec<f32>>>,
    bilinear: Vec<Vec<Vec<f32>>>,
}

impl Tables {
    fn new() -> Self {
        let c: Vec<Vec<f32>> = (0..CONDITIONS).map(c_vec).collect();
        let z: Vec<Vec<f32>> = (0..Z_COUNT).map(onehot).collect();
        let concat_raw = (0..CONDITIONS)
            .map(|ci| (0..Z_COUNT).map(|zi| concat_input(ci, zi)).collect())
            .collect();
        let concat_onehot = (0..CONDITIONS)
            .map(|ci| (0..Z_COUNT).map(|zi| concat_onehot_input(ci, zi)).collect())
            .collect();
        let bilinear = (0..CONDITIONS)
            .map(|ci| {
                (0..Z_COUNT)
                    .map(|zi| bilinear_features(ci, zi, true))
                    .collect()
            })
            .collect();
        Self {
            c,
            z,
            concat_raw,
            concat_onehot,
            bilinear,
        }
    }
}

struct Concat {
    hidden: TernaryLinear,
    output: TernaryLinear,
    hidden_latent: Adam,
    hidden_scale: Adam,
    output_latent: Adam,
    output_scale: Adam,
}

impl Concat {
    fn new(seed: u64, hidden_n: usize, input_width: usize) -> Self {
        let mut s1 = seed ^ 0xE4A4_2026;
        let mut s2 = seed ^ 0xE4B4_2026;
        let hidden = TernaryLinear::new(
            hidden_n,
            input_width,
            |_, _| uniform(&mut s1) as f32,
            Ste::Identity,
            CONCAT_LATENT_LR,
            1.0 / (input_width as f32).sqrt(),
        );
        let output = TernaryLinear::new(
            OUTPUTS,
            hidden_n,
            |_, _| uniform(&mut s2) as f32,
            Ste::Identity,
            CONCAT_LATENT_LR,
            1.0 / (hidden_n as f32).sqrt(),
        );
        Self {
            hidden,
            output,
            hidden_latent: Adam::new(hidden_n * input_width, CONCAT_LATENT_LR),
            hidden_scale: Adam::new(hidden_n, CONCAT_SCALE_LR),
            output_latent: Adam::new(OUTPUTS * hidden_n, CONCAT_LATENT_LR),
            output_scale: Adam::new(OUTPUTS, CONCAT_SCALE_LR),
        }
    }

    fn train_step(&mut self, x: &[f32], target: &[f32]) {
        let h: Vec<f32> = self.hidden.forward(x).iter().map(|v| v.tanh()).collect();
        let pre = self.output.forward(&h);
        let dy: Vec<f32> = pre.iter().zip(target).map(|(y, t)| y - t).collect();
        let dh = self.output.train_step_with_grad_adam(
            &h,
            &dy,
            &mut self.output_latent,
            &mut self.output_scale,
        );
        let dh_hidden: Vec<f32> = dh.iter().zip(&h).map(|(g, h)| g * (1.0 - h * h)).collect();
        let _ = self.hidden.train_step_with_grad_adam(
            x,
            &dh_hidden,
            &mut self.hidden_latent,
            &mut self.hidden_scale,
        );
    }

    fn logits(&self, x: &[f32]) -> Vec<f32> {
        let h: Vec<f32> = self.hidden.forward(x).iter().map(|v| v.tanh()).collect();
        self.output.forward(&h)
    }
}

fn train_concat(
    seed: u64,
    held: &[usize; 4],
    inputs: &[Vec<Vec<f32>>],
    hidden_n: usize,
    epochs: usize,
) -> Concat {
    let input_width = inputs[0][0].len();
    let mut model = Concat::new(seed, hidden_n, input_width);
    let samples: Vec<(usize, usize)> = (0..CONDITIONS)
        .filter(|c| !held.contains(c))
        .flat_map(|c| (0..Z_COUNT).map(move |z| (c, z)))
        .collect();
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0x5EED_4A4;
    for _ in 0..epochs {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z) = samples[idx];
            let t = target(c, z).map(f32::from);
            model.train_step(&inputs[c][z], &t);
        }
    }
    model
}

struct Bilinear {
    layer: TernaryLinear,
    latent: Adam,
    scale: Adam,
}

impl Bilinear {
    fn new(seed: u64) -> Self {
        let mut s = seed ^ 0xE4B4_2026;
        Self {
            layer: TernaryLinear::new(
                OUTPUTS,
                BITS * Z_COUNT,
                |_, _| uniform(&mut s) as f32,
                Ste::Identity,
                0.002,
                0.25,
            ),
            latent: Adam::new(OUTPUTS * BITS * Z_COUNT, 0.002),
            scale: Adam::new(OUTPUTS, 0.01),
        }
    }

    fn train_step(&mut self, x: &[f32], target: &[f32]) {
        let y = self.layer.forward(x);
        let dy: Vec<f32> = y.iter().zip(target).map(|(y, t)| y - t).collect();
        let _ = self
            .layer
            .train_step_with_grad_adam(x, &dy, &mut self.latent, &mut self.scale);
    }

    fn logits(&self, x: &[f32]) -> Vec<f32> {
        self.layer.forward(x)
    }
}

fn train_bilinear(seed: u64, held: &[usize; 4], tables: &Tables, use_z: bool) -> Bilinear {
    let mut model = Bilinear::new(seed);
    let samples: Vec<(usize, usize)> = (0..CONDITIONS)
        .filter(|c| !held.contains(c))
        .flat_map(|c| (0..Z_COUNT).map(move |z| (c, z)))
        .collect();
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0xB114_4A4;
    for _ in 0..BILINEAR_EPOCHS {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z) = samples[idx];
            let t = target(c, z).map(f32::from);
            let x = if use_z {
                &tables.bilinear[c][z]
            } else {
                &tables.bilinear[c][0]
            };
            model.train_step(x, &t);
        }
    }
    model
}

struct Factor {
    u: TernaryLinear,
    v: TernaryLinear,
    u_latent: Adam,
    u_scale: Adam,
    v_latent: Adam,
    v_scale: Adam,
    rank: usize,
}

impl Factor {
    fn new(seed: u64, rank: usize) -> Self {
        let mut su = seed ^ 0xF4A4_2026;
        let mut sv = seed ^ 0xF4B5_2026;
        let rows = OUTPUTS * rank;
        Self {
            u: TernaryLinear::new(
                rows,
                BITS,
                |_, _| uniform(&mut su) as f32,
                Ste::Identity,
                0.002,
                0.25,
            ),
            v: TernaryLinear::new(
                rows,
                Z_COUNT,
                |_, _| uniform(&mut sv) as f32,
                Ste::Identity,
                0.002,
                0.25,
            ),
            u_latent: Adam::new(rows * BITS, 0.002),
            u_scale: Adam::new(rows, 0.01),
            v_latent: Adam::new(rows * Z_COUNT, 0.002),
            v_scale: Adam::new(rows, 0.01),
            rank,
        }
    }

    fn components(&self, c: &[f32], z: &[f32]) -> (Vec<f32>, Vec<f32>) {
        (self.u.forward(c), self.v.forward(z))
    }

    fn logits(&self, c: &[f32], z: &[f32]) -> Vec<f32> {
        let (uc, vz) = self.components(c, z);
        (0..OUTPUTS)
            .map(|k| {
                (0..self.rank)
                    .map(|r| uc[k * self.rank + r] * vz[k * self.rank + r])
                    .sum()
            })
            .collect()
    }

    fn train_step(&mut self, c: &[f32], z: &[f32], target: &[f32]) {
        let (uc, vz) = self.components(c, z);
        let mut dy = Vec::with_capacity(OUTPUTS);
        for k in 0..OUTPUTS {
            let y: f32 = (0..self.rank)
                .map(|r| uc[k * self.rank + r] * vz[k * self.rank + r])
                .sum();
            dy.push(y - target[k]);
        }
        let mut d_uc = vec![0.0f32; OUTPUTS * self.rank];
        let mut d_vz = vec![0.0f32; OUTPUTS * self.rank];
        for k in 0..OUTPUTS {
            for r in 0..self.rank {
                let pos = k * self.rank + r;
                d_uc[pos] = dy[k] * vz[pos];
                d_vz[pos] = dy[k] * uc[pos];
            }
        }
        let _ = self
            .u
            .train_step_with_grad_adam(c, &d_uc, &mut self.u_latent, &mut self.u_scale);
        let _ = self
            .v
            .train_step_with_grad_adam(z, &d_vz, &mut self.v_latent, &mut self.v_scale);
    }
}

fn train_factor(seed: u64, held: &[usize; 4], rank: usize, tables: &Tables) -> Factor {
    let mut model = Factor::new(seed, rank);
    let samples: Vec<(usize, usize)> = (0..CONDITIONS)
        .filter(|c| !held.contains(c))
        .flat_map(|c| (0..Z_COUNT).map(move |z| (c, z)))
        .collect();
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0xF4C4_4A4;
    for _ in 0..FACTOR_EPOCHS {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z) = samples[idx];
            let t = target(c, z).map(f32::from);
            model.train_step(&tables.c[c], &tables.z[z], &t);
        }
    }
    model
}

fn model_seed(fold: usize, seed: usize) -> u64 {
    0xE4A4_0000_u64 + fold as u64 * 97 + seed as u64 * 4099
}

pub fn run() {
    let tables = Tables::new();
    let mut concat_raw = Acc::default();
    let mut concat_onehot = Acc::default();
    let mut bilinear = Acc::default();
    let mut factor2 = Acc::default();
    let mut factor4 = Acc::default();
    let mut dead = Acc::default();
    let mut count = 0usize;
    for (fi, held) in FOLDS.iter().enumerate() {
        for si in 0..SEEDS {
            let seed = model_seed(fi, si);
            let cm_raw = train_concat(
                seed,
                held,
                &tables.concat_raw,
                CONCAT_RAW_HIDDEN,
                CONCAT_RAW_EPOCHS,
            );
            concat_raw.add(&score(|c, z| cm_raw.logits(&tables.concat_raw[c][z]), held));

            let cm = train_concat(
                seed,
                held,
                &tables.concat_onehot,
                CONCAT_HIDDEN,
                CONCAT_EPOCHS,
            );
            concat_onehot.add(&score(|c, z| cm.logits(&tables.concat_onehot[c][z]), held));

            let bm = train_bilinear(seed, held, &tables, true);
            bilinear.add(&score(|c, z| bm.logits(&tables.bilinear[c][z]), held));

            let f2 = train_factor(seed, held, 2, &tables);
            factor2.add(&score(|c, z| f2.logits(&tables.c[c], &tables.z[z]), held));

            let f4 = train_factor(seed, held, 4, &tables);
            factor4.add(&score(|c, z| f4.logits(&tables.c[c], &tables.z[z]), held));

            let dm = train_bilinear(seed, held, &tables, false);
            dead.add(&score(|c, _z| dm.logits(&tables.bilinear[c][0]), held));
            count += 1;
        }
    }
    println!(
        "E4 scale sweep (16 c x 27 z x 3 outputs; 4 folds x {} seeds = {} models/arch; 95% t CI over models):",
        SEEDS, count
    );
    concat_raw.line("concat-raw");
    concat_onehot.line("concat-onehot");
    bilinear.line("bilinear");
    factor2.line("factor-r2");
    factor4.line("factor-r4");
    dead.line("bilinear dead-z");
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashSet;

    #[test]
    fn folds_cover_all_conditions_once() {
        let mut seen = [0usize; CONDITIONS];
        for held in FOLDS {
            for c in held {
                seen[c] += 1;
            }
        }
        assert!(seen.iter().all(|&n| n == 1));
    }

    #[test]
    fn selectors_use_all_condition_bits_and_distinct_functions() {
        let mut used = [false; BITS];
        let mut per_output = [[false; BITS]; OUTPUTS];
        let mut functions: HashSet<Vec<usize>> = HashSet::new();
        for z in 0..Z_COUNT {
            for (k, s) in selectors(z).iter().copied().enumerate() {
                used[s] = true;
                per_output[k][s] = true;
            }
            let row: Vec<usize> = (0..CONDITIONS)
                .map(|c| {
                    let t = target(c, z);
                    t.iter()
                        .map(|&v| (v + 1) as usize)
                        .fold(0, |a, v| a * 2 + v)
                })
                .collect();
            functions.insert(row);
        }
        assert!(used.iter().all(|&v| v));
        assert!(per_output.iter().all(|row| row.iter().all(|&v| v)));
        assert_eq!(functions.len(), Z_COUNT);
    }

    #[test]
    fn bilinear_features_are_one_hot_in_z() {
        for z in 0..Z_COUNT {
            let f = bilinear_features(3, z, true);
            let active: Vec<usize> = (0..f.len()).filter(|&i| f[i] != 0.0).collect();
            assert_eq!(active.len(), BITS);
            assert!(active.iter().all(|i| i % Z_COUNT == z));
        }
    }

    #[test]
    fn only_all_equal_conditions_are_uniform() {
        let uniform: Vec<usize> = (0..CONDITIONS).filter(|&c| is_uniform(c)).collect();
        assert_eq!(uniform, vec![0, CONDITIONS - 1]);
    }

    #[test]
    fn concat_onehot_features_are_one_hot_in_z() {
        for z in 0..Z_COUNT {
            let f = concat_onehot_input(5, z);
            assert_eq!(f.len(), BITS + Z_COUNT + 1);
            assert_eq!(f[..BITS], c_vec(5)[..]);
            let active: Vec<usize> = (BITS..BITS + Z_COUNT).filter(|&i| f[i] != 0.0).collect();
            assert_eq!(active, vec![BITS + z]);
            assert_eq!(f[BITS + Z_COUNT], 1.0);
        }
    }
}
