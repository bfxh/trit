//! E3 冲突任务向量：同一 base 上微调目标真正相反/交叉的任务，观察任务向量
//! 坐标冲突、合并满足率与实际行为掉点，并与同稀疏度、同支集/冲突数随机对照。
//!
//! 覆盖 2 层 / 3 层三值 MLP，以及弱混合 base 与一致三比特多数强 base；
//! 仍是 4-bit 玩具夹具，不是 f32 大模型。

mod controls;
mod mlp;
mod stats;

use controls::{matched_pair, random_task};
use mlp::Mlp;
use stats::{Agg, PairRec, ci95, mean};
use trit_wspace::Trit;
use trit_wspace::net::Net;
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;

use super::{edit_map, min_satisfied, trit_diff_vec};

const INPUTS: usize = 4;
const HIDDEN: usize = 16;
const TASKS: usize = 4;
const SEEDS: usize = 8;
const PATTERNS: usize = 16;
const RANDOM_TRIALS: usize = 8;
const FINETUNE_EPOCHS: usize = 600;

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

/// 一致强 base 的辅助任务：前三个输入位的多数函数（无平局）。
fn aux_label(index: usize) -> i8 {
    let p = pattern(index);
    if p[0] + p[1] + p[2] > 0.0 { 1 } else { -1 }
}

#[derive(Clone, Copy, Debug)]
enum BaseKind {
    /// 在 4 个互斥任务的混合标签上训练（早期停止保留非零输出）。
    Mixed,
    /// 在三比特多数辅助函数上训练到一致拟合。
    Majority3,
}

#[derive(Clone, Copy)]
struct Config {
    name: &'static str,
    widths: &'static [usize],
    base: BaseKind,
    base_epochs: usize,
}

const CONFIGS: &[Config] = &[
    Config {
        name: "weak-2l",
        widths: &[4, HIDDEN, 1],
        base: BaseKind::Mixed,
        base_epochs: 50,
    },
    Config {
        name: "weak-3l",
        widths: &[4, HIDDEN, HIDDEN, 1],
        base: BaseKind::Mixed,
        base_epochs: 30,
    },
    Config {
        name: "strong-3l",
        widths: &[4, HIDDEN, HIDDEN, 1],
        base: BaseKind::Majority3,
        base_epochs: 300,
    },
];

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

fn aux_accuracy(net: &Net) -> f64 {
    let hit = (0..PATTERNS)
        .filter(|&index| {
            net.forward(&trit_pattern(index)).expect("forward")[0].to_i8() == aux_label(index)
        })
        .count();
    hit as f64 / PATTERNS as f64
}

struct Geometry {
    jaccard: f64,
    conflicts: usize,
    cosine: f64,
    inter: usize,
}

fn geometry(base: &Net, a: &TaskVector, b: &TaskVector) -> Geometry {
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
    Geometry {
        jaccard: if union > 0 {
            inter as f64 / union as f64
        } else {
            0.0
        },
        conflicts,
        cosine: if na * nb > 0.0 { dot / (na * nb) } else { 0.0 },
        inter,
    }
}

struct Cis {
    all: (f64, f64, f64),
    same: (f64, f64, f64),
    matched: (f64, f64, f64),
    delta_same: (f64, f64, f64),
    delta_matched: (f64, f64, f64),
    opposite: (f64, f64, f64),
    cross: (f64, f64, f64),
}

struct Summary {
    cfg: &'static Config,
    base_acc: f64,
    base_zero: f64,
    base_aux: Option<f64>,
    tuned: f64,
    edits: f64,
    all: Agg,
    opposite: Agg,
    cross: Agg,
    corr_jaccard: f64,
    corr_conflicts: f64,
    corr_cosine: f64,
    cis: Cis,
}

fn is_opposite(i: usize, j: usize) -> bool {
    (i, j) == (0, 1) || (i, j) == (2, 3)
}

fn aggregate(pairs: &[PairRec]) -> Agg {
    let mut a = Agg::default();
    for &rec in pairs {
        a.push(rec);
    }
    a.mean()
}

fn run_config(cfg: &'static Config) -> Summary {
    let inputs: Vec<[f32; 4]> = (0..PATTERNS).map(pattern).collect();
    let mut base_accs = Vec::new();
    let mut base_zero_fracs = Vec::new();
    let mut base_auxs = Vec::new();
    let mut tuned_accs = Vec::new();
    let mut edit_counts = Vec::new();
    let mut all_pairs = Vec::new();
    let mut per_seed_all = Vec::new();
    let mut per_seed_same = Vec::new();
    let mut per_seed_matched = Vec::new();
    let mut per_seed_opposite = Vec::new();
    let mut per_seed_cross = Vec::new();
    let mut rand_seed = 0xE3CC_2026u64;

    for seed_index in 0..SEEDS {
        let seed = 0xE300_u64 + seed_index as u64 * 4099;
        let mut model = Mlp::new(cfg.widths, seed);
        match cfg.base {
            BaseKind::Mixed => {
                let mut xs = Vec::new();
                let mut ys = Vec::new();
                for index in 0..PATTERNS {
                    for task in 0..TASKS {
                        xs.push(pattern(index));
                        ys.push(label(index, task));
                    }
                }
                model.train(&xs, &ys, cfg.base_epochs);
            }
            BaseKind::Majority3 => {
                let ys: Vec<i8> = (0..PATTERNS).map(aux_label).collect();
                model.train(&inputs, &ys, cfg.base_epochs);
            }
        }
        let base = model.to_net();
        base_zero_fracs.push(zero_fraction(&base));
        if matches!(cfg.base, BaseKind::Majority3) {
            base_auxs.push(aux_accuracy(&base));
        }

        let mut task_vectors = Vec::new();
        for task in 0..TASKS {
            let mut tuned = model.clone();
            let labels: Vec<i8> = (0..PATTERNS).map(|i| label(i, task)).collect();
            tuned.train(&inputs, &labels, FINETUNE_EPOCHS);
            let net = tuned.to_net();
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
                let geo = geometry(&base, &task_vectors[i], &task_vectors[j]);
                let merged =
                    merge_tasks(&base, &[task_vectors[i].clone(), task_vectors[j].clone()])
                        .expect("merge");
                let sat = min_satisfied(&base, &merged, &task_vectors[i], &task_vectors[j]);
                let acc = accuracy(&merged, i).min(accuracy(&merged, j));

                let mut random_acc = 0.0;
                for _ in 0..RANDOM_TRIALS {
                    let ra = random_task(&base, task_vectors[i].edits().len(), &mut rand_seed);
                    let rb = random_task(&base, task_vectors[j].edits().len(), &mut rand_seed);
                    let rmerged =
                        merge_tasks(&base, &[ra.clone(), rb.clone()]).expect("random merge");
                    random_acc += accuracy(&rmerged, i).min(accuracy(&rmerged, j));
                }
                random_acc /= RANDOM_TRIALS as f64;

                let mut matched_acc = 0.0;
                for _ in 0..RANDOM_TRIALS {
                    let (ra, rb) = matched_pair(
                        &base,
                        task_vectors[i].edits().len(),
                        task_vectors[j].edits().len(),
                        geo.inter,
                        geo.conflicts,
                        &mut rand_seed,
                    );
                    let rmerged =
                        merge_tasks(&base, &[ra.clone(), rb.clone()]).expect("matched merge");
                    matched_acc += accuracy(&rmerged, i).min(accuracy(&rmerged, j));
                }
                matched_acc /= RANDOM_TRIALS as f64;

                let rec = PairRec {
                    jaccard: geo.jaccard,
                    conflicts: geo.conflicts,
                    cosine: geo.cosine,
                    sat,
                    acc,
                    random_acc,
                    matched_acc,
                };
                all_pairs.push(rec);
                seed_all.push(rec);
                if is_opposite(i, j) {
                    seed_opposite.push(rec);
                } else {
                    seed_cross.push(rec);
                }
            }
        }
        let all_mean = seed_all.mean();
        per_seed_all.push(all_mean.acc);
        per_seed_same.push(all_mean.random_acc);
        per_seed_matched.push(all_mean.matched_acc);
        per_seed_opposite.push(seed_opposite.mean().acc);
        per_seed_cross.push(seed_cross.mean().acc);
    }

    let all = aggregate(&all_pairs);
    let pair_count = TASKS * (TASKS - 1) / 2;
    let opposite_pairs: Vec<PairRec> = all_pairs
        .iter()
        .enumerate()
        .filter(|(pair_idx, _)| matches!(pair_idx % pair_count, 0 | 5))
        .map(|(_, rec)| *rec)
        .collect();
    let cross_pairs: Vec<PairRec> = all_pairs
        .iter()
        .enumerate()
        .filter(|(pair_idx, _)| !matches!(pair_idx % pair_count, 0 | 5))
        .map(|(_, rec)| *rec)
        .collect();
    let opposite = aggregate(&opposite_pairs);
    let cross = aggregate(&cross_pairs);

    let jaccards: Vec<f64> = all_pairs.iter().map(|p| p.jaccard).collect();
    let conflicts: Vec<f64> = all_pairs.iter().map(|p| p.conflicts as f64).collect();
    let cosines: Vec<f64> = all_pairs.iter().map(|p| p.cosine).collect();
    let accs: Vec<f64> = all_pairs.iter().map(|p| p.acc).collect();

    let deltas_same: Vec<f64> = per_seed_all
        .iter()
        .zip(&per_seed_same)
        .map(|(a, b)| a - b)
        .collect();
    let deltas_matched: Vec<f64> = per_seed_all
        .iter()
        .zip(&per_seed_matched)
        .map(|(a, b)| a - b)
        .collect();

    Summary {
        cfg,
        base_acc: mean(&base_accs),
        base_zero: mean(&base_zero_fracs),
        base_aux: if base_auxs.is_empty() {
            None
        } else {
            Some(mean(&base_auxs))
        },
        tuned: mean(&tuned_accs),
        edits: mean(&edit_counts.iter().map(|v| *v as f64).collect::<Vec<_>>()),
        all,
        opposite,
        cross,
        corr_jaccard: crate::latent::util::pearson(&jaccards, &accs),
        corr_conflicts: crate::latent::util::pearson(&conflicts, &accs),
        corr_cosine: crate::latent::util::pearson(&cosines, &accs),
        cis: Cis {
            all: ci95(&per_seed_all),
            same: ci95(&per_seed_same),
            matched: ci95(&per_seed_matched),
            delta_same: ci95(&deltas_same),
            delta_matched: ci95(&deltas_matched),
            opposite: ci95(&per_seed_opposite),
            cross: ci95(&per_seed_cross),
        },
    }
}

fn print_summary(s: &Summary) {
    let aux = s
        .base_aux
        .map(|v| format!(" base_aux_acc={v:.3}"))
        .unwrap_or_default();
    let ci = |(m, lo, hi): (f64, f64, f64)| format!("{m:.3} [{lo:.3},{hi:.3}]");
    let ci_unit =
        |(m, lo, hi): (f64, f64, f64)| format!("{m:.3} [{:.3},{:.3}]", lo.max(0.0), hi.min(1.0));
    println!(
        "  config={} widths={:?} base={:?} base_epochs={}:",
        s.cfg.name, s.cfg.widths, s.cfg.base, s.cfg.base_epochs
    );
    println!(
        "    base_acc={:.3} base_zero_frac={:.3}{} tuned_acc_mean={:.3} edit_count_mean={:.2}",
        s.base_acc, s.base_zero, aux, s.tuned, s.edits
    );
    println!(
        "    pairs={} conflict_pairs={} jaccard_mean={:.3} conflicts_mean={:.2} cosine_mean={:.3} min_sat_mean={:.3} min_task_acc_mean={:.3}",
        s.all.count,
        s.all.conflict_pairs,
        s.all.jaccard,
        s.all.conflicts,
        s.all.cosine,
        s.all.sat,
        s.all.acc
    );
    println!(
        "    opposite: pairs={} conflict_pairs={} conflicts_mean={:.2} min_sat={:.3} min_task_acc={:.3} random_same={:.3} random_matched={:.3}",
        s.opposite.count,
        s.opposite.conflict_pairs,
        s.opposite.conflicts,
        s.opposite.sat,
        s.opposite.acc,
        s.opposite.random_acc,
        s.opposite.matched_acc
    );
    println!(
        "    cross: pairs={} conflict_pairs={} conflicts_mean={:.2} min_sat={:.3} min_task_acc={:.3} random_same={:.3} random_matched={:.3}",
        s.cross.count,
        s.cross.conflict_pairs,
        s.cross.conflicts,
        s.cross.sat,
        s.cross.acc,
        s.cross.random_acc,
        s.cross.matched_acc
    );
    println!(
        "    seed_ci95: all={} random_same={} delta_same={} random_matched={} delta_matched={} opposite={} cross={}",
        ci_unit(s.cis.all),
        ci_unit(s.cis.same),
        ci(s.cis.delta_same),
        ci_unit(s.cis.matched),
        ci(s.cis.delta_matched),
        ci_unit(s.cis.opposite),
        ci_unit(s.cis.cross)
    );
    println!(
        "    corr(jaccard,min_acc)={:.3} corr(conflicts,min_acc)={:.3} corr(cosine,min_acc)={:.3}",
        s.corr_jaccard, s.corr_conflicts, s.corr_cosine
    );
}

pub fn run() {
    println!(
        "E3 conflict task vectors (tasks +-x0/+-x1, {SEEDS} seeds, inputs={PATTERNS}/task, {} configs)",
        CONFIGS.len()
    );
    for cfg in CONFIGS {
        let summary = run_config(cfg);
        print_summary(&summary);
    }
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
    fn strong_base_aux_task_is_balanced_and_partially_correlated() {
        let positive = (0..PATTERNS).filter(|&i| aux_label(i) == 1).count();
        assert_eq!(positive, PATTERNS / 2);
        for task in 0..TASKS {
            let matches = (0..PATTERNS)
                .filter(|&i| aux_label(i) == label(i, task))
                .count();
            let expected = if task & 1 == 0 { 12 } else { 4 };
            assert_eq!(matches, expected, "task={task}");
        }
    }

    #[test]
    fn configs_cover_two_and_three_layers_with_nonzero_base_epochs() {
        assert_eq!(CONFIGS[0].widths.len(), 3);
        assert!(CONFIGS[1].widths.len() == 4 && CONFIGS[2].widths.len() == 4);
        assert!(CONFIGS.iter().all(|c| c.base_epochs > 0));
        assert_ne!(CONFIGS[1].base as u8, CONFIGS[2].base as u8);
    }
}
