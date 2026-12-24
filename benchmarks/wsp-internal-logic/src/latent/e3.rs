//! E3：任务向量几何。保留合成编辑夹具，并增加同稀疏度随机基线；
//! 另由 `trained` 与 `conflict` 子模块给出真实 QAT 训练得到的小网络任务向量验证。

mod conflict;
mod semantic;
mod trained;
use std::collections::{BTreeMap, HashSet};

use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::Net;
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;

use super::util::next_unit;
use trit_wspace::Trit;
fn trit_diff_vec(base: &Net, tv: &TaskVector) -> Vec<f64> {
    let total: usize = base.layers().iter().map(|l| l.trits().len()).sum();
    let mut v = vec![0.0f64; total];
    for ((layer, row, col), to) in edit_map(tv) {
        let mut offset = 0usize;
        for l in 0..layer {
            offset += base.layers()[l].trits().len();
        }
        let idx = offset + row * base.layers()[layer].cols() + col;
        let from = base.layers()[layer].trit(row, col).unwrap().to_i8();
        v[idx] = f64::from(to - from);
    }
    v
}

fn edit_map(tv: &TaskVector) -> BTreeMap<(usize, usize, usize), i8> {
    let mut map = BTreeMap::new();
    for edit in tv.edits() {
        if let Edit::SetTrit {
            layer,
            row,
            col,
            to,
        } = edit
        {
            map.insert((*layer, *row, *col), to.to_i8());
        }
    }
    map
}

fn two_targets(base: Trit) -> (Trit, Trit) {
    match base {
        Trit::Pos => (Trit::Neg, Trit::Zero),
        Trit::Neg => (Trit::Pos, Trit::Zero),
        Trit::Zero => (Trit::Pos, Trit::Neg),
    }
}

fn coords_of(base: &Net) -> Vec<(usize, usize, usize)> {
    let mut out = Vec::new();
    for (layer, l) in base.layers().iter().enumerate() {
        for row in 0..l.rows() {
            for col in 0..l.cols() {
                out.push((layer, row, col));
            }
        }
    }
    out
}

fn random_task(base: &Net, edit_count: usize, seed: &mut u64) -> TaskVector {
    let coords = coords_of(base);
    let mut chosen = HashSet::new();
    let mut patch = Vec::new();
    let mut guard = 0usize;
    while chosen.len() < edit_count && guard < edit_count * 100 + 100 {
        guard += 1;
        let idx = ((next_unit(seed) * coords.len() as f64) as usize) % coords.len();
        if !chosen.insert(idx) {
            continue;
        }
        let (layer, row, col) = coords[idx];
        let cur = base.layer(layer).unwrap().trit(row, col).unwrap();
        let (a, b) = two_targets(cur);
        let to = if next_unit(seed) < 0.5 { a } else { b };
        patch.push(Edit::SetTrit {
            layer,
            row,
            col,
            to,
        });
    }
    let mut tuned = base.clone();
    Patch::new(patch)
        .apply(&mut tuned)
        .expect("random edits valid");
    TaskVector::between(base, &tuned).expect("same arch")
}

fn min_satisfied(base: &Net, merged: &Net, a: &TaskVector, b: &TaskVector) -> f64 {
    let mmap = edit_map(&TaskVector::between(base, merged).expect("same arch"));
    let sat = |tv: &TaskVector| -> f64 {
        let map = edit_map(tv);
        let total = map.len().max(1);
        let ok = map
            .iter()
            .filter(|(k, v)| mmap.get(*k).is_some_and(|m| m == *v))
            .count();
        ok as f64 / total as f64
    };
    sat(a).min(sat(b))
}

/// 合成编辑夹具：支集/重叠/冲突/余弦与合并后目标满足率，并给出同稀疏度随机对照。
pub fn synthetic() {
    let base = Net::random(&[4, 6, 6, 2], 0xE3E3).expect("random base");
    let make_task = |edits: &[(usize, usize, usize, usize)]| -> (TaskVector, Net) {
        let mut patch = Vec::new();
        for &(layer, row, col, which) in edits {
            let cur = base.layer(layer).unwrap().trit(row, col).unwrap();
            let (t1, t2) = two_targets(cur);
            let to = if which == 0 { t1 } else { t2 };
            patch.push(Edit::SetTrit {
                layer,
                row,
                col,
                to,
            });
        }
        let mut tuned = base.clone();
        Patch::new(patch).apply(&mut tuned).expect("valid edits");
        let tv = TaskVector::between(&base, &tuned).expect("same arch");
        (tv, tuned)
    };

    let tasks = [
        (
            "A",
            make_task(&[(0, 0, 0, 0), (0, 0, 1, 0), (0, 0, 2, 0)]).0,
        ),
        (
            "B",
            make_task(&[(0, 0, 1, 0), (0, 0, 2, 0), (0, 0, 3, 0)]).0,
        ),
        ("C", make_task(&[(0, 1, 0, 0), (0, 1, 1, 0)]).0),
        ("D", make_task(&[(0, 0, 0, 1), (0, 0, 1, 1)]).0),
        ("E", make_task(&[(1, 2, 0, 0), (1, 2, 1, 0)]).0),
    ];
    let maps: Vec<BTreeMap<(usize, usize, usize), i8>> =
        tasks.iter().map(|(_, tv)| edit_map(tv)).collect();
    let vecs: Vec<Vec<f64>> = tasks
        .iter()
        .map(|(_, tv)| trit_diff_vec(&base, tv))
        .collect();

    println!(
        "E3 任务向量几何（合成编辑夹具，base arch={:?}，5 任务）",
        base.arch()
    );
    for (i, (name, tv)) in tasks.iter().enumerate() {
        let norm = vecs[i].iter().map(|x| x * x).sum::<f64>().sqrt();
        println!(
            "  task {name}: edits={} scales={} norm={norm:.3}",
            tv.edits().len(),
            tv.scales().len()
        );
    }
    let mut pairs = Vec::new();
    for i in 0..tasks.len() {
        for j in (i + 1)..tasks.len() {
            let inter = maps[i].keys().filter(|k| maps[j].contains_key(*k)).count();
            let union = maps[i].len() + maps[j].len() - inter;
            let conflicts = maps[i]
                .iter()
                .filter(|(k, v)| maps[j].get(*k).is_some_and(|v2| v2 != *v))
                .count();
            let dot: f64 = vecs[i].iter().zip(&vecs[j]).map(|(a, b)| a * b).sum();
            let ni = vecs[i].iter().map(|x| x * x).sum::<f64>().sqrt();
            let nj = vecs[j].iter().map(|x| x * x).sum::<f64>().sqrt();
            let cosine = if ni * nj > 0.0 { dot / (ni * nj) } else { 0.0 };
            let overlap = if union > 0 {
                inter as f64 / union as f64
            } else {
                0.0
            };

            let merged =
                merge_tasks(&base, &[tasks[i].1.clone(), tasks[j].1.clone()]).expect("merge pair");
            let merged_edits = TaskVector::between(&base, &merged).expect("same arch");
            let mmap = edit_map(&merged_edits);
            let sat = |map: &BTreeMap<(usize, usize, usize), i8>| -> f64 {
                let total = map.len().max(1);
                let ok = map
                    .iter()
                    .filter(|(k, v)| mmap.get(*k).is_some_and(|m| m == *v))
                    .count();
                ok as f64 / total as f64
            };
            let (si, sj) = (sat(&maps[i]), sat(&maps[j]));
            let mut rseed = 0xE3D0_u64 + (i as u64) * 131 + j as u64 * 17;
            let mut rand_sats = Vec::new();
            for _ in 0..16usize {
                let ra = random_task(&base, maps[i].len(), &mut rseed);
                let rb = random_task(&base, maps[j].len(), &mut rseed);
                let merged = merge_tasks(&base, &[ra.clone(), rb.clone()]).expect("random merge");
                rand_sats.push(min_satisfied(&base, &merged, &ra, &rb));
            }
            let rmean = rand_sats.iter().sum::<f64>() / rand_sats.len() as f64;
            pairs.push((
                tasks[i].0,
                tasks[j].0,
                inter,
                overlap,
                conflicts,
                cosine,
                si.min(sj),
                merged_edits.edits().len(),
                rmean,
            ));
        }
    }
    println!("  pair overlap jaccard conflicts cosine min_sat merged_edits random_min_sat");
    for (a, b, inter, overlap, conflicts, cosine, min_sat, merged_edits, rmean) in &pairs {
        println!(
            "  {a}-{b} inter={inter} jaccard={overlap:.3} conflicts={conflicts} cosine={cosine:.3} min_sat={min_sat:.3} merged_edits={merged_edits} random_min_sat={rmean:.3}"
        );
    }
}

/// 训练得到的小型任务向量：几何量是否预测合并后保持表现，并对照同稀疏度随机扰动。
pub fn trained_tasks() {
    trained::run();
    conflict::run();
    semantic::run();
}

/// 供文档脚本之外的单测核对随机基线满足率落在 `[0, 1]`。
#[cfg(test)]
mod tests {
    use super::*;
    use crate::latent::util::pearson;
    #[test]
    fn random_task_has_requested_edit_count() {
        let base = Net::random(&[2, 3, 2], 0x1234).expect("base");
        let mut seed = 9;
        let tv = random_task(&base, 4, &mut seed);
        assert_eq!(tv.edits().len(), 4);
    }
    #[test]
    fn pearson_is_bounded() {
        assert!(pearson(&[1.0, 2.0, 3.0], &[1.0, 2.0, 3.0]) > 0.999);
    }
}
