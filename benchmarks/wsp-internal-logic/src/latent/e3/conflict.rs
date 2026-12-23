//! E3 冲突任务向量：同一 base 上微调目标真正相反/交叉的任务，观察任务向量
//! 坐标冲突、合并满足率与实际行为掉点，并与同稀疏度随机扰动对照。
//!
//! 这里是两层三值 MLP（4→16→1，隐藏层 sign STE），不是 f32 大模型。

use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;
use trit_wspace::Trit;
use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::{Layer, Net};
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;

use super::{edit_map, min_satisfied, trit_diff_vec, two_targets};
use crate::latent::util::{next_unit, pearson, uniform};

const INPUTS: usize = 4;
const HIDDEN: usize = 16;
const TASKS: usize = 4;
const SEEDS: usize = 8;
const PATTERNS: usize = 16;
const RANDOM_TRIALS: usize = 8;

fn pattern(index: usize) -> [f32; INPUTS] {
    let mut out = [0.0f32; INPUTS];
    for (bit, value) in out.iter_mut().enumerate() {
        *value = if (index >> bit) & 1 == 1 { 1.0 } else { -1.0 };
    }
    out
}

fn trit_pattern(index: usize) -> Vec<Trit> {
    pattern(index)
        .iter()
        .map(|v| if *v > 0.0 { Trit::Pos } else { Trit::Neg })
        .collect()
}

/// 4 个任务：+x0、-x0、+x1、-x1；任务对 0-1、2-3 是同一输入位的相反目标（真冲突）。
fn label(index: usize, task: usize) -> i8 {
    let bit = (index >> (task >> 1)) & 1;
    let value = if bit == 1 { 1 } else { -1 };
    if task & 1 == 0 { value } else { -value }
}

#[derive(Clone)]
struct Mlp {
    l1: TernaryLinear,
    l2: TernaryLinear,
}

impl Mlp {
    fn new(seed: u64) -> Self {
        let mut s = seed ^ 0xE3C0_2026;
        let l1 = TernaryLinear::new(
            HIDDEN,
            INPUTS,
            |_, _| uniform(&mut s) as f32,
            Ste::Identity,
            0.005,
            0.5,
        );
        let l2 = TernaryLinear::new(
            1,
            HIDDEN,
            |_, _| uniform(&mut s) as f32,
            Ste::Identity,
            0.005,
            0.5,
        );
        Self { l1, l2 }
    }

    /// 两层 QAT：隐藏层前向对 `l1.forward` 的标量输出取 sign，反向按 STE
    /// 把 `dh` 直接传给 `l1`。
    fn train(&mut self, samples: &[(usize, usize)], epochs: usize) {
        let mut o1 = Adam::new(HIDDEN * INPUTS, 0.005);
        let mut s1 = Adam::new(HIDDEN, 0.0);
        let mut o2 = Adam::new(HIDDEN, 0.005);
        let mut s2 = Adam::new(1, 0.0);
        let mut order: Vec<usize> = (0..samples.len()).collect();
        let mut shuffle = 0x9E37_79B9_u64 ^ (epochs as u64);
        for _ in 0..epochs {
            for i in (1..order.len()).rev() {
                let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
                order.swap(i, j);
            }
            for &idx in &order {
                let (sample, task) = samples[idx];
                let x = pattern(sample);
                let z1 = self.l1.forward(&x);
                let h: Vec<f32> = z1
                    .iter()
                    .map(|v| {
                        if *v > 0.0 {
                            1.0
                        } else if *v < 0.0 {
                            -1.0
                        } else {
                            0.0
                        }
                    })
                    .collect();
                let y = self.l2.forward(&h)[0];
                let dy = y - f32::from(label(sample, task));
                let dh = self
                    .l2
                    .train_step_with_grad_adam(&h, &[dy], &mut o2, &mut s2);
                let _ = self.l1.train_step_with_grad_adam(&x, &dh, &mut o1, &mut s1);
            }
        }
    }

    fn to_net(&self) -> Net {
        let layer = |linear: &TernaryLinear| -> Layer {
            let rows = linear.rows();
            let cols = linear.cols();
            let flat: Vec<i8> = linear.quantized().into_iter().flatten().collect();
            Layer::with_scales(
                rows,
                cols,
                &flat,
                &vec![0i8; rows],
                linear.scales().to_vec(),
            )
            .expect("layer")
        };
        Net::new(vec![layer(&self.l1), layer(&self.l2)]).expect("net")
    }
}

fn zero_fraction(net: &Net) -> f64 {
    let zeros = (0..PATTERNS)
        .filter(|&index| net.forward(&trit_pattern(index)).expect("forward")[0].to_i8() == 0)
        .count();
    zeros as f64 / PATTERNS as f64
}

fn accuracy(net: &Net, task: usize) -> f64 {
    let mut hit = 0usize;
    for index in 0..PATTERNS {
        let out = net.forward(&trit_pattern(index)).expect("forward");
        if out[0].to_i8() == label(index, task) {
            hit += 1;
        }
    }
    hit as f64 / PATTERNS as f64
}

fn geometry(base: &Net, a: &TaskVector, b: &TaskVector) -> (f64, usize, f64) {
    let ma = edit_map(a);
    let mb = edit_map(b);
    let inter = ma.keys().filter(|k| mb.contains_key(*k)).count();
    let union = ma.len() + mb.len() - inter;
    let conflicts = ma
        .iter()
        .filter(|(k, v)| mb.get(*k).is_some_and(|v2| v2 != *v))
        .count();
    let va = trit_diff_vec(base, a);
    let vb = trit_diff_vec(base, b);
    let dot: f64 = va.iter().zip(&vb).map(|(x, y)| x * y).sum();
    let na = va.iter().map(|x| x * x).sum::<f64>().sqrt();
    let nb = vb.iter().map(|x| x * x).sum::<f64>().sqrt();
    let cosine = if na * nb > 0.0 { dot / (na * nb) } else { 0.0 };
    let jaccard = if union > 0 {
        inter as f64 / union as f64
    } else {
        0.0
    };
    (jaccard, conflicts, cosine)
}

fn random_task(base: &Net, edit_count: usize, seed: &mut u64) -> TaskVector {
    let total: usize = base.layers().iter().map(|l| l.trits().len()).sum();
    let mut used = vec![false; total];
    let mut patch = Vec::new();
    let mut guard = 0usize;
    while patch.len() < edit_count && guard < edit_count * 100 + 100 {
        guard += 1;
        let idx = ((next_unit(seed) * total as f64) as usize) % total;
        if used[idx] {
            continue;
        }
        used[idx] = true;
        let mut offset = 0usize;
        for (layer_idx, layer) in base.layers().iter().enumerate() {
            let n = layer.trits().len();
            if idx < offset + n {
                let local = idx - offset;
                let (row, col) = (local / layer.cols(), local % layer.cols());
                let cur = layer.trit(row, col).unwrap();
                let (a, b) = two_targets(cur);
                let to = if next_unit(seed) < 0.5 { a } else { b };
                patch.push(Edit::SetTrit {
                    layer: layer_idx,
                    row,
                    col,
                    to,
                });
                break;
            }
            offset += n;
        }
    }
    let mut tuned = base.clone();
    Patch::new(patch).apply(&mut tuned).expect("random patch");
    TaskVector::between(base, &tuned).expect("task vector")
}

#[derive(Clone, Copy)]
struct PairRec {
    jaccard: f64,
    conflicts: usize,
    cosine: f64,
    sat: f64,
    acc: f64,
}

#[derive(Default, Clone, Copy)]
struct Agg {
    count: usize,
    jaccard: f64,
    conflicts: f64,
    cosine: f64,
    sat: f64,
    acc: f64,
    random_acc: f64,
    conflict_pairs: usize,
}

impl Agg {
    fn push(&mut self, rec: PairRec, random_acc: f64) {
        self.count += 1;
        self.jaccard += rec.jaccard;
        self.conflicts += rec.conflicts as f64;
        self.cosine += rec.cosine;
        self.sat += rec.sat;
        self.acc += rec.acc;
        self.random_acc += random_acc;
        if rec.conflicts > 0 {
            self.conflict_pairs += 1;
        }
    }

    fn mean(self) -> Self {
        let n = self.count.max(1) as f64;
        Self {
            count: self.count,
            jaccard: self.jaccard / n,
            conflicts: self.conflicts / n,
            cosine: self.cosine / n,
            sat: self.sat / n,
            acc: self.acc / n,
            random_acc: self.random_acc / n,
            conflict_pairs: self.conflict_pairs,
        }
    }
}

fn ci95(seed_means: &[f64]) -> (f64, f64, f64) {
    let n = seed_means.len() as f64;
    let mean = seed_means.iter().sum::<f64>() / n;
    let var = seed_means.iter().map(|v| (v - mean).powi(2)).sum::<f64>() / (n - 1.0).max(1.0);
    let se = (var / n).sqrt();
    let t = match seed_means.len() {
        0..=2 => 12.706,
        3 => 2.306,
        4 => 2.132,
        5 => 2.571,
        6 => 2.447,
        7 => 2.365,
        8 => 2.306,
        _ => 1.96,
    };
    (mean, mean - t * se, mean + t * se)
}

pub fn run() {
    let mut all_pairs: Vec<(usize, usize, PairRec, f64)> = Vec::new();
    let mut per_seed_all = Vec::new();
    let mut per_seed_random = Vec::new();
    let mut per_seed_opposite = Vec::new();
    let mut per_seed_cross = Vec::new();
    let mut base_accs = Vec::new();
    let mut base_zero_fracs = Vec::new();
    let mut tuned_accs = Vec::new();
    let mut edit_counts = Vec::new();
    let mut rand_seed = 0xE3CC_2026u64;

    for seed_index in 0..SEEDS {
        let seed = 0xE300_u64 + seed_index as u64 * 4099;
        let mut base_model = Mlp::new(seed);
        let mut base_samples = Vec::new();
        for index in 0..PATTERNS {
            for task in 0..TASKS {
                base_samples.push((index, task));
            }
        }
        base_model.train(&base_samples, 50); // 50轮保留非零 base，避免混合标签下输出层完全塌缩
        let base = base_model.to_net();
        base_zero_fracs.push(zero_fraction(&base));

        let mut task_vectors = Vec::new();
        for task in 0..TASKS {
            let mut model = base_model.clone();
            let samples: Vec<(usize, usize)> = (0..PATTERNS).map(|index| (index, task)).collect();
            model.train(&samples, 600);
            let net = model.to_net();
            let tv = TaskVector::between(&base, &net).expect("same arch");
            edit_counts.push(tv.edits().len());
            tuned_accs.push(accuracy(&net, task));
            base_accs.push(accuracy(&base, task));
            task_vectors.push(tv);
        }

        let mut seed_all = Agg::default();
        let mut seed_opposite = Agg::default();
        let mut seed_cross = Agg::default();
        for i in 0..TASKS {
            for j in (i + 1)..TASKS {
                let (jaccard, conflicts, cosine) =
                    geometry(&base, &task_vectors[i], &task_vectors[j]);
                let merged =
                    merge_tasks(&base, &[task_vectors[i].clone(), task_vectors[j].clone()])
                        .expect("merge");
                let sat = min_satisfied(&base, &merged, &task_vectors[i], &task_vectors[j]);
                let ai = accuracy(&merged, i);
                let aj = accuracy(&merged, j);
                let rec = PairRec {
                    jaccard,
                    conflicts,
                    cosine,
                    sat,
                    acc: ai.min(aj),
                };

                let mut rand_acc = 0.0;
                for _ in 0..RANDOM_TRIALS {
                    let ra = random_task(&base, task_vectors[i].edits().len(), &mut rand_seed);
                    let rb = random_task(&base, task_vectors[j].edits().len(), &mut rand_seed);
                    let rmerged =
                        merge_tasks(&base, &[ra.clone(), rb.clone()]).expect("random merge");
                    rand_acc += accuracy(&rmerged, i).min(accuracy(&rmerged, j));
                }
                let rand_acc = rand_acc / RANDOM_TRIALS as f64;
                all_pairs.push((i, j, rec, rand_acc));
                seed_all.push(rec, rand_acc);
                if (i, j) == (0, 1) || (i, j) == (2, 3) {
                    seed_opposite.push(rec, rand_acc);
                } else {
                    seed_cross.push(rec, rand_acc);
                }
            }
        }
        let all_mean = seed_all.mean();
        let opposite_mean = seed_opposite.mean();
        let cross_mean = seed_cross.mean();
        per_seed_all.push(all_mean.acc);
        per_seed_random.push(all_mean.random_acc);
        per_seed_opposite.push(opposite_mean.acc);
        per_seed_cross.push(cross_mean.acc);
    }

    let all = {
        let mut a = Agg::default();
        for &(_, _, rec, rand) in &all_pairs {
            a.push(rec, rand);
        }
        a.mean()
    };
    let opposite = {
        let mut a = Agg::default();
        for &(i, j, rec, rand) in &all_pairs {
            if (i, j) == (0, 1) || (i, j) == (2, 3) {
                a.push(rec, rand);
            }
        }
        a.mean()
    };
    let cross = {
        let mut a = Agg::default();
        for &(i, j, rec, rand) in &all_pairs {
            if !((i, j) == (0, 1) || (i, j) == (2, 3)) {
                a.push(rec, rand);
            }
        }
        a.mean()
    };

    let mean = |v: &[f64]| v.iter().sum::<f64>() / v.len().max(1) as f64;
    let jaccards: Vec<f64> = all_pairs.iter().map(|p| p.2.jaccard).collect();
    let conflicts: Vec<f64> = all_pairs.iter().map(|p| p.2.conflicts as f64).collect();
    let cosines: Vec<f64> = all_pairs.iter().map(|p| p.2.cosine).collect();
    let accs: Vec<f64> = all_pairs.iter().map(|p| p.2.acc).collect();
    let sats: Vec<f64> = all_pairs.iter().map(|p| p.2.sat).collect();
    let randoms: Vec<f64> = all_pairs.iter().map(|p| p.3).collect();

    let (ci_mean, ci_lo, ci_hi) = ci95(&per_seed_all);
    let (r_mean, r_lo, r_hi) = ci95(&per_seed_random);
    let (o_mean, o_lo, o_hi) = ci95(&per_seed_opposite);
    let (c_mean, c_lo, c_hi) = ci95(&per_seed_cross);
    let deltas: Vec<f64> = per_seed_all
        .iter()
        .zip(&per_seed_random)
        .map(|(a, b)| a - b)
        .collect();
    let (d_mean, d_lo, d_hi) = ci95(&deltas);

    println!(
        "E3 conflict task vectors (4x16x1 sign-hidden MLP, tasks +-x0/+-x1, {SEEDS} seeds, inputs={PATTERNS}/task)"
    );
    println!(
        "  base_acc={:.3} base_zero_frac={:.3} tuned_acc_mean={:.3} edit_count_mean={:.2}",
        mean(&base_accs),
        mean(&base_zero_fracs),
        mean(&tuned_accs),
        mean(&edit_counts.iter().map(|v| *v as f64).collect::<Vec<_>>())
    );
    println!(
        "  pairs={} conflict_pairs={} jaccard_mean={:.3} conflicts_mean={:.2} cosine_mean={:.3} min_sat_mean={:.3} min_task_acc_mean={:.3}",
        all_pairs.len(),
        all.conflict_pairs,
        all.jaccard,
        all.conflicts,
        all.cosine,
        mean(&sats),
        mean(&accs)
    );
    println!(
        "  opposite_pairs={} conflict_pairs={} conflicts_mean={:.2} min_sat_mean={:.3} min_task_acc_mean={:.3} random_acc_mean={:.3}",
        opposite.count,
        opposite.conflict_pairs,
        opposite.conflicts,
        opposite.sat,
        opposite.acc,
        opposite.random_acc
    );
    println!(
        "  cross_pairs={} conflict_pairs={} conflicts_mean={:.2} min_sat_mean={:.3} min_task_acc_mean={:.3} random_acc_mean={:.3}",
        cross.count, cross.conflict_pairs, cross.conflicts, cross.sat, cross.acc, cross.random_acc
    );
    println!(
        "  random_same_sparsity: min_task_acc_mean={:.3} (trials={})",
        mean(&randoms),
        all_pairs.len() * RANDOM_TRIALS
    );
    println!(
        "  corr(jaccard,min_acc)={:.3} corr(conflicts,min_acc)={:.3} corr(cosine,min_acc)={:.3}",
        pearson(&jaccards, &accs),
        pearson(&conflicts, &accs),
        pearson(&cosines, &accs)
    );
    println!(
        "  seed_ci95: all={:.3} [{:.3},{:.3}] random={:.3} [{:.3},{:.3}] delta={:.3} [{:.3},{:.3}] opposite={:.3} [{:.3},{:.3}] cross={:.3} [{:.3},{:.3}]",
        ci_mean,
        ci_lo.max(0.0),
        ci_hi.min(1.0),
        r_mean,
        r_lo.max(0.0),
        r_hi.min(1.0),
        d_mean,
        d_lo,
        d_hi,
        o_mean,
        o_lo.max(0.0),
        o_hi.min(1.0),
        c_mean,
        c_lo.max(0.0),
        c_hi.min(1.0)
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn conflict_pair_labels_are_opposite() {
        for index in 0..PATTERNS {
            assert_eq!(label(index, 0), -label(index, 1));
            assert_eq!(label(index, 2), -label(index, 3));
        }
    }

    #[test]
    fn ci95_brackets_mean() {
        let (mean, lo, hi) = ci95(&[0.1, 0.2, 0.3, 0.4]);
        assert!((mean - 0.25).abs() < 1e-12);
        assert!(lo < mean && mean < hi);
    }
}
