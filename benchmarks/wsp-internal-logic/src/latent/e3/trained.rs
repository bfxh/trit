//! E3 的真实训练任务向量：用 `trit-train` 训练小型单层三值网络，
//! 从同一 base 微调出 4 个任务模型，测几何量、合并满足率与 held-out 准确率。

use trit_train::layer::{Adam, TernaryLinear};
use trit_train::quant::Ste;
use trit_wspace::Trit;
use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::{Layer, Net};
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;

use super::{edit_map, min_satisfied, trit_diff_vec};
use crate::latent::util::{next_unit, pearson, uniform};

const INPUTS: usize = 8;
const TASKS: usize = 4;
const SEEDS: usize = 4;
const TRAIN_SAMPLES: usize = 8;
const HELDOUT_SAMPLES: usize = 8;
const HELDOUT_PATTERNS: [usize; HELDOUT_SAMPLES] = [0, 3, 5, 6, 9, 10, 12, 15];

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

fn label(index: usize, task: usize) -> i8 {
    if pattern(index)[task] > 0.0 { 1 } else { -1 }
}

fn new_layer(seed: u64) -> TernaryLinear {
    let mut s = seed ^ 0xE3FA_2026;
    TernaryLinear::new(
        1,
        INPUTS,
        |_, _| uniform(&mut s) as f32,
        Ste::Identity,
        0.01,
        0.5,
    )
}

fn train(layer: &mut TernaryLinear, samples: &[(usize, usize)], epochs: usize) {
    let mut latent_opt = Adam::new(INPUTS, 0.005);
    let mut scale_opt = Adam::new(1, 0.0);
    let mut order: Vec<usize> = (0..samples.len()).collect();
    let mut shuffle = 0x9E37_79B9_u64;
    for _ in 0..epochs {
        for i in (1..order.len()).rev() {
            let j = ((next_unit(&mut shuffle) * (i + 1) as f64) as usize) % (i + 1);
            order.swap(i, j);
        }
        for &idx in &order {
            let (sample, task) = samples[idx];
            let x = pattern(sample);
            let target = f32::from(label(sample, task));
            let y = layer.forward(&x)[0];
            let _ =
                layer.train_step_with_grad_adam(&x, &[y - target], &mut latent_opt, &mut scale_opt);
        }
    }
}

fn to_net(layer: &TernaryLinear) -> Net {
    let rows = layer.rows();
    let cols = layer.cols();
    let flat: Vec<i8> = layer.quantized().into_iter().flatten().collect();
    let out = Layer::with_scales(rows, cols, &flat, &vec![0i8; rows], layer.scales().to_vec())
        .expect("layer");
    Net::new(vec![out]).expect("net")
}

fn accuracy(net: &Net, indices: &[usize], task: usize) -> f64 {
    let mut hit = 0usize;
    for &index in indices {
        let out = net.forward(&trit_pattern(index)).expect("forward");
        if out[0].to_i8() == label(index, task) {
            hit += 1;
        }
    }
    hit as f64 / indices.len().max(1) as f64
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
    let cols = base.layers()[0].cols();
    let total = base.layers()[0].trits().len();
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
        let (row, col) = (idx / cols, idx % cols);
        let cur = base.layers()[0].trit(row, col).unwrap();
        let to = match (cur, next_unit(seed) < 0.5) {
            (Trit::Pos, true) => Trit::Neg,
            (Trit::Pos, false) => Trit::Zero,
            (Trit::Neg, true) => Trit::Pos,
            (Trit::Neg, false) => Trit::Zero,
            (Trit::Zero, true) => Trit::Pos,
            (Trit::Zero, false) => Trit::Neg,
        };
        patch.push(Edit::SetTrit {
            layer: 0,
            row,
            col,
            to,
        });
    }
    let mut tuned = base.clone();
    Patch::new(patch).apply(&mut tuned).expect("random patch");
    TaskVector::between(base, &tuned).expect("task vector")
}

#[derive(Default)]
struct RandomAgg {
    sat: Vec<f64>,
    acc: Vec<f64>,
}

fn eval_random_pair(
    base: &Net,
    a: &TaskVector,
    b: &TaskVector,
    task_a: usize,
    task_b: usize,
    heldout: &[usize],
    seed: &mut u64,
    agg: &mut RandomAgg,
) {
    let ra = random_task(base, a.edits().len(), seed);
    let rb = random_task(base, b.edits().len(), seed);
    let merged = merge_tasks(base, &[ra.clone(), rb.clone()]).expect("random merge");
    agg.sat.push(min_satisfied(base, &merged, &ra, &rb));
    let aa = accuracy(&merged, heldout, task_a);
    let ab = accuracy(&merged, heldout, task_b);
    agg.acc.push(aa.min(ab));
}

/// 训练 4 个任务、4 个种子，每个任务留 8 个输入作 held-out；
/// 同时跑同稀疏度随机扰动对照与几何量/准确率相关性。
pub fn run() {
    let train_indices: Vec<usize> = (0..TRAIN_SAMPLES + HELDOUT_SAMPLES)
        .filter(|index| !HELDOUT_PATTERNS.contains(index))
        .collect();
    let heldout: Vec<usize> = HELDOUT_PATTERNS.to_vec();
    let mut all_pairs = Vec::new();
    let mut random = RandomAgg::default();
    let mut base_accs = Vec::new();
    let mut tuned_accs = Vec::new();
    let mut edits_counts = Vec::new();
    let mut rand_seed = 0xE3AA_2026u64;

    for seed_index in 0..SEEDS {
        let seed = 0xE300_u64 + seed_index as u64 * 4099;
        let mut base_layer = new_layer(seed);
        let mut base_samples = Vec::new();
        for index in 0..TRAIN_SAMPLES + HELDOUT_SAMPLES {
            for task in 0..TASKS {
                base_samples.push((index, task));
            }
        }
        train(&mut base_layer, &base_samples, 300);
        let base = to_net(&base_layer);

        let mut task_vectors = Vec::new();
        for task in 0..TASKS {
            let mut layer = base_layer.clone();
            let samples: Vec<(usize, usize)> =
                train_indices.iter().map(|&index| (index, task)).collect();
            train(&mut layer, &samples, 400);
            let net = to_net(&layer);
            let tv = TaskVector::between(&base, &net).expect("same arch");
            edits_counts.push(tv.edits().len());
            tuned_accs.push(accuracy(&net, &heldout, task));
            base_accs.push(accuracy(&base, &heldout, task));
            task_vectors.push(tv);
        }
        for i in 0..TASKS {
            for j in (i + 1)..TASKS {
                let (jaccard, conflicts, cosine) =
                    geometry(&base, &task_vectors[i], &task_vectors[j]);
                let merged =
                    merge_tasks(&base, &[task_vectors[i].clone(), task_vectors[j].clone()])
                        .expect("merge");
                let min_sat = min_satisfied(&base, &merged, &task_vectors[i], &task_vectors[j]);
                let acc_i = accuracy(&merged, &heldout, i);
                let acc_j = accuracy(&merged, &heldout, j);
                let min_acc = acc_i.min(acc_j);
                all_pairs.push((jaccard, conflicts, cosine, min_sat, min_acc));
                for _ in 0..8 {
                    eval_random_pair(
                        &base,
                        &task_vectors[i],
                        &task_vectors[j],
                        i,
                        j,
                        &heldout,
                        &mut rand_seed,
                        &mut random,
                    );
                }
            }
        }
    }

    let mean = |v: &[f64]| v.iter().sum::<f64>() / v.len().max(1) as f64;
    let jaccards: Vec<f64> = all_pairs.iter().map(|p| p.0).collect();
    let conflicts: Vec<f64> = all_pairs.iter().map(|p| p.1 as f64).collect();
    let cosines: Vec<f64> = all_pairs.iter().map(|p| p.2).collect();
    let sats: Vec<f64> = all_pairs.iter().map(|p| p.3).collect();
    let accs: Vec<f64> = all_pairs.iter().map(|p| p.4).collect();
    let edit_mean = mean(&edits_counts.iter().map(|v| *v as f64).collect::<Vec<_>>());
    let base_mean = mean(&base_accs);
    let tuned_mean = mean(&tuned_accs);
    println!(
        "E3 trained task vectors (8x1 trit layer, 4 tasks, {SEEDS} seeds, heldout={HELDOUT_SAMPLES}/task)"
    );
    println!(
        "  base_holdout_acc={base_mean:.3} tuned_holdout_acc_mean={tuned_mean:.3} edit_count_mean={edit_mean:.2}"
    );
    println!(
        "  real_pairs={} jaccard_mean={:.3} conflicts_mean={:.2} cosine_mean={:.3} min_sat_mean={:.3} min_task_acc_mean={:.3}",
        all_pairs.len(),
        mean(&jaccards),
        mean(&conflicts),
        mean(&cosines),
        mean(&sats),
        mean(&accs)
    );
    println!(
        "  random_same_sparsity: min_sat_mean={:.3} min_task_acc_mean={:.3} (trials={})",
        mean(&random.sat),
        mean(&random.acc),
        random.sat.len()
    );
    println!(
        "  corr(jaccard,min_acc)={:.3} corr(conflicts,min_acc)={:.3} corr(cosine,min_acc)={:.3}",
        pearson(&jaccards, &accs),
        pearson(&conflicts, &accs),
        pearson(&cosines, &accs)
    );
}
