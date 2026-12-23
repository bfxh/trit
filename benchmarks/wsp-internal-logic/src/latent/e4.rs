//! E4：离散码本条件生成 toy。保留手写 live/dead 对照，并新增可训练三值生成器：
//! 8 个条件（6 个训练、2 个 held-out）× 9 个 z 码，2 个输出 trit。
use super::util::{next_unit, uniform};
use std::collections::{BTreeMap, HashSet};
use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;
use trit_wspace::Trit;
use trit_wspace::net::{Layer, Net};
mod generalization;
mod scale;

fn out_index(out: &[Trit]) -> usize {
    let a = (out[0].to_i8() + 1) as usize;
    let b = (out[1].to_i8() + 1) as usize;
    a * 3 + b
}

fn cond_mutual_info(outputs: &[Vec<usize>]) -> f64 {
    let c_count = outputs.len();
    let z_count = outputs.first().map_or(0, Vec::len);
    if c_count == 0 || z_count == 0 {
        return 0.0;
    }
    let total = (c_count * z_count) as f64;
    let mut mi = 0.0f64;
    for row in outputs {
        let mut freq: BTreeMap<usize, usize> = BTreeMap::new();
        for &y in row {
            *freq.entry(y).or_insert(0) += 1;
        }
        for &y in row {
            let p_y_c = freq[&y] as f64 / z_count as f64;
            mi += (1.0 / total) * (1.0 / p_y_c).log2();
        }
    }
    mi
}

fn summary(label: &str, outputs: &[Vec<usize>]) -> (f64, usize, usize, usize, usize) {
    let c_count = outputs.len();
    let z_count = outputs.first().map_or(0, Vec::len);
    let mut distinct = HashSet::new();
    let mut used = HashSet::new();
    for row in outputs {
        for &y in row {
            distinct.insert(y);
        }
    }
    for z in 0..z_count {
        used.insert((0..c_count).map(|c| outputs[c][z]).collect::<Vec<_>>());
    }
    let mut swap_changed = 0usize;
    let mut swap_total = 0usize;
    for row in outputs {
        for a in 0..z_count {
            for b in (a + 1)..z_count {
                swap_total += 1;
                if row[a] != row[b] {
                    swap_changed += 1;
                }
            }
        }
    }
    let cmi = cond_mutual_info(outputs);
    println!(
        "E4 {label}: pairs={} distinct_outputs={} z_codes_used={}/{z_count} swap_changed={}/{} ({:.3}) I(Z;Y|C)={cmi:.3} bits",
        c_count * z_count,
        distinct.len(),
        used.len(),
        swap_changed,
        swap_total,
        swap_changed as f64 / swap_total.max(1) as f64
    );
    (cmi, distinct.len(), used.len(), swap_changed, swap_total)
}

fn build_hand_generator(use_z: bool) -> Net {
    let (w0, w1) = if use_z {
        (vec![1, 0, 1, 0, 0], vec![0, 1, 0, 1, 1])
    } else {
        (vec![1, 0, 0, 0, 0], vec![0, 1, 0, 0, 1])
    };
    let mut trits = Vec::new();
    trits.extend_from_slice(&w0);
    trits.extend_from_slice(&w1);
    let layer = Layer::new(2, 5, &trits, &[0, 0]).expect("generator layer");
    Net::new(vec![layer]).expect("generator net")
}

fn hand_z() -> Vec<[Trit; 2]> {
    (-1..=1)
        .flat_map(|a| (-1..=1).map(move |b| [Trit::from_i8(a).unwrap(), Trit::from_i8(b).unwrap()]))
        .collect()
}

fn hand_conditions() -> Vec<[Trit; 2]> {
    vec![
        [Trit::Neg, Trit::Neg],
        [Trit::Neg, Trit::Pos],
        [Trit::Pos, Trit::Neg],
        [Trit::Pos, Trit::Pos],
    ]
}

fn hand_table(use_z: bool) -> Vec<Vec<usize>> {
    let net = build_hand_generator(use_z);
    let cs = hand_conditions();
    let zs = hand_z();
    cs.iter()
        .map(|c| {
            zs.iter()
                .map(|z| {
                    let input = [c[0], c[1], z[0], z[1], Trit::Pos];
                    out_index(&net.forward(&input).expect("generator forward"))
                })
                .collect()
        })
        .collect()
}

// ---- 可训练生成器：8 条件 × 9 码本 ----

const COND_BITS: usize = 3;
const OUTPUTS: usize = 2;
const HIDDEN: usize = 256;
const EPOCHS: usize = 600;
const HELDOUT: [usize; 2] = [2, 5];

fn condition(index: usize) -> [i8; COND_BITS] {
    let mut c = [-1i8; COND_BITS];
    for (bit, value) in c.iter_mut().enumerate() {
        *value = if (index >> bit) & 1 == 1 { 1 } else { -1 };
    }
    c
}

/// z 码 `z∈{-1,0,+1}²` 映射到输出选择器 `(i0,i1) ∈ {0,1,2}²`：
/// `y = (c[i0], c[i1])`。9 个 z 对应 9 个不同的 c→y 函数。
fn target(c_index: usize, z_index: usize) -> [i8; OUTPUTS] {
    let c = condition(c_index);
    let z0 = z_index / 3;
    let z1 = z_index % 3;
    [c[z0], c[z1]]
}

fn input_of(c_index: usize, z_index: usize, use_z: bool) -> Vec<f32> {
    let c = condition(c_index);
    let z0 = (z_index / 3) as i8 - 1;
    let z1 = (z_index % 3) as i8 - 1;
    let mut input = vec![
        f32::from(c[0]),
        f32::from(c[1]),
        f32::from(c[2]),
        if use_z { f32::from(z0) } else { 0.0 },
        if use_z { f32::from(z1) } else { 0.0 },
        1.0,
    ];
    if !use_z {
        input[3] = 0.0;
        input[4] = 0.0;
    }
    input
}

struct Trainable {
    hidden: TernaryLinear,
    output: TernaryLinear,
    hidden_latent_opt: Adam,
    hidden_scale_opt: Adam,
    output_latent_opt: Adam,
    output_scale_opt: Adam,
}

impl Trainable {
    fn new(seed: u64) -> Self {
        let mut s1 = seed ^ 0xE4A1_2026;
        let mut s2 = seed ^ 0xE4B2_2026;
        let hidden = TernaryLinear::new(
            HIDDEN,
            COND_BITS + 3,
            |_, _| uniform(&mut s1) as f32,
            Ste::Identity,
            0.002,
            1.0 / ((COND_BITS + 3) as f32).sqrt(),
        );
        let output = TernaryLinear::new(
            OUTPUTS,
            HIDDEN,
            |_, _| uniform(&mut s2) as f32,
            Ste::Identity,
            0.002,
            1.0 / (HIDDEN as f32).sqrt(),
        );
        Self {
            hidden,
            output,
            hidden_latent_opt: Adam::new(HIDDEN * (COND_BITS + 3), 0.002),
            hidden_scale_opt: Adam::new(HIDDEN, 0.0002),
            output_latent_opt: Adam::new(OUTPUTS * HIDDEN, 0.002),
            output_scale_opt: Adam::new(OUTPUTS, 0.0002),
        }
    }

    fn hidden_activation(&self, x: &[f32]) -> Vec<f32> {
        self.hidden.forward(x).iter().map(|v| v.tanh()).collect()
    }

    fn train_step(&mut self, x: &[f32], target: &[f32]) {
        let h = self.hidden_activation(x);
        let pre = self.output.forward(&h);
        let dy: Vec<f32> = pre.iter().zip(target).map(|(y, t)| y - t).collect();
        let dh = self.output.train_step_with_grad_adam(
            &h,
            &dy,
            &mut self.output_latent_opt,
            &mut self.output_scale_opt,
        );
        let dh_hidden: Vec<f32> = dh.iter().zip(&h).map(|(g, h)| g * (1.0 - h * h)).collect();
        let _ = self.hidden.train_step_with_grad_adam(
            x,
            &dh_hidden,
            &mut self.hidden_latent_opt,
            &mut self.hidden_scale_opt,
        );
    }

    fn output_logits(&self, x: &[f32]) -> Vec<f32> {
        let h = self.hidden_activation(x);
        self.output.forward(&h)
    }
}

fn train_generator(use_z: bool, seed: u64) -> Trainable {
    let mut model = Trainable::new(seed);
    let mut samples = Vec::new();
    for c in 0..(1usize << COND_BITS) {
        if HELDOUT.contains(&c) {
            continue;
        }
        for z in 0..9usize {
            let t = target(c, z);
            samples.push((c, z, [f32::from(t[0]), f32::from(t[1])]));
        }
    }
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = seed ^ 0x5EED_2026;
    for _ in 0..EPOCHS {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (c, z, target) = samples[idx];
            let x = input_of(c, z, use_z);
            model.train_step(&x, &target);
        }
    }
    model
}

fn eval_generator(net: &Trainable, use_z: bool) -> (Vec<Vec<usize>>, usize, usize, usize, usize) {
    let mut outputs = vec![vec![0usize; 9]; 1usize << COND_BITS];
    let (mut train_exact, mut train_total) = (0usize, 0usize);
    let (mut held_exact, mut held_total) = (0usize, 0usize);
    for c in 0..(1usize << COND_BITS) {
        for z in 0..9usize {
            let x = input_of(c, z, use_z);
            let logits = net.output_logits(&x);
            let a = if logits[0] > 0.0 { 2 } else { 0 };
            let b = if logits[1] > 0.0 { 2 } else { 0 };
            outputs[c][z] = a * 3 + b;
            let t = target(c, z);
            let exact = (logits[0] > 0.0) == (t[0] > 0) && (logits[1] > 0.0) == (t[1] > 0);
            if HELDOUT.contains(&c) {
                held_total += 1;
                if exact {
                    held_exact += 1;
                }
            } else {
                train_total += 1;
                if exact {
                    train_exact += 1;
                }
            }
        }
    }
    (outputs, train_exact, train_total, held_exact, held_total)
}

fn run_trained(label: &str, use_z: bool) {
    let net = train_generator(use_z, 0xE4C0_2026);
    let (outputs, train_exact, train_total, held_exact, held_total) = eval_generator(&net, use_z);
    let train_rows: Vec<Vec<usize>> = outputs
        .iter()
        .enumerate()
        .filter(|(c, _)| !HELDOUT.contains(c))
        .map(|(_, row)| row.clone())
        .collect();
    let (cmi, _distinct, used, swap_changed, swap_total) = summary(label, &train_rows);
    let mut held_swap = 0usize;
    let mut held_swap_total = 0usize;
    for (c, row) in outputs.iter().enumerate() {
        if !HELDOUT.contains(&c) {
            continue;
        }
        for a in 0..9 {
            for b in (a + 1)..9 {
                held_swap_total += 1;
                if row[a] != row[b] {
                    held_swap += 1;
                }
            }
        }
    }
    println!(
        "  train_conditions=6 train_exact={train_exact}/{train_total} heldout_exact={held_exact}/{held_total} heldout_swap_changed={held_swap}/{held_swap_total} z_codes_used={used}/9 I={cmi:.3} swap={swap_changed}/{swap_total}"
    );
}

/// `--latent` 的 E4：手写 toy 对照 + 可训练三值生成器（6 训练条件、2 held-out c）。
pub fn demo() {
    let live = hand_table(true);
    let dead = hand_table(false);
    summary("live-z", &live);
    summary("dead-z(对照)", &dead);
    run_trained("trained-live-z", true);
    run_trained("trained-dead-z(对照)", false);
    generalization::run();
    scale::run();
}
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cmi_zero_when_z_ignored() {
        let outputs: Vec<Vec<usize>> = (0..4).map(|c| vec![c; 9]).collect();
        assert!(cond_mutual_info(&outputs).abs() < 1e-9);
    }

    #[test]
    fn target_codes_are_distinct_functions_over_all_conditions() {
        let outputs: Vec<Vec<usize>> = (0..8)
            .map(|c| {
                (0..9)
                    .map(|z| {
                        let t = target(c, z);
                        ((t[0] + 1) as usize) * 3 + (t[1] + 1) as usize
                    })
                    .collect()
            })
            .collect();
        let used: HashSet<Vec<usize>> = (0..9)
            .map(|z| (0..8).map(|c| outputs[c][z]).collect())
            .collect();
        assert_eq!(used.len(), 9);
    }
}
