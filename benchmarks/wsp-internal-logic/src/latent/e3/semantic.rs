//! E3 语义距离控制：把随机编辑任务向量定义出的 16 位真值表当作任务函数，
//! 在**完全固定**的编辑数、支集交集与冲突数下，回归真值表语义距离与合并掉点。
//!
//! 对照的是已有 conflict 实验的 matched random 只匹配几何、不匹配函数语义：
//! 这里几何由构造保证不变，任务函数的真值表汉明距离是唯一变化的量。

use trit_wspace::Trit;
use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::Net;
use trit_wspace::task::TaskVector;
use trit_wspace::task_merge::merge_tasks;

use crate::latent::e3::{min_satisfied, two_targets};
use crate::latent::util::next_unit;
use crate::latent::util::pearson;

const PATTERNS: usize = 16;
const SEEDS: usize = 8;
const TRIALS: usize = 128;

type Coord = (usize, usize, usize);

#[derive(Clone, Copy)]
struct Geometry {
    name: &'static str,
    n_a: usize,
    n_b: usize,
    inter: usize,
    conflicts: usize,
}

const GEOMS: &[Geometry] = &[
    Geometry {
        name: "disjoint-12",
        n_a: 12,
        n_b: 12,
        inter: 0,
        conflicts: 0,
    },
    Geometry {
        name: "shared4-c0",
        n_a: 12,
        n_b: 12,
        inter: 4,
        conflicts: 0,
    },
    Geometry {
        name: "shared4-c2",
        n_a: 12,
        n_b: 12,
        inter: 4,
        conflicts: 2,
    },
    Geometry {
        name: "shared4-c4",
        n_a: 12,
        n_b: 12,
        inter: 4,
        conflicts: 4,
    },
];

#[derive(Clone, Copy)]
struct Rec {
    sem_dist: f64,
    min_acc: f64,
    min_sat: f64,
}

fn coords(base: &Net) -> Vec<Coord> {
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

fn trit_at(base: &Net, (layer, row, col): Coord) -> Trit {
    base.layers()[layer].trit(row, col).expect("trit")
}

fn random_target(base: &Net, coord: Coord, seed: &mut u64) -> Trit {
    let (a, b) = two_targets(trit_at(base, coord));
    if next_unit(seed) < 0.5 { a } else { b }
}

fn pick_unique(
    total: usize,
    count: usize,
    seed: &mut u64,
    used: &mut [bool],
    out: &mut Vec<usize>,
) {
    let start = out.len();
    let mut guard = 0usize;
    while out.len() - start < count && guard < count * 100 + 100 {
        guard += 1;
        let idx = ((next_unit(seed) * total as f64) as usize) % total;
        if used[idx] {
            continue;
        }
        used[idx] = true;
        out.push(idx);
    }
    assert_eq!(out.len() - start, count, "not enough unique coords");
}

fn apply_edits(base: &Net, edits: &[(Coord, Trit)]) -> Net {
    let patch: Vec<Edit> = edits
        .iter()
        .map(|&((layer, row, col), to)| Edit::SetTrit {
            layer,
            row,
            col,
            to,
        })
        .collect();
    let mut tuned = base.clone();
    Patch::new(patch).apply(&mut tuned).expect("valid edits");
    tuned
}

/// 固定几何地生成两个任务向量及其调参后网络。
fn fixed_geometry_pair(
    base: &Net,
    geom: Geometry,
    seed: &mut u64,
) -> (TaskVector, TaskVector, Net, Net) {
    assert!(geom.inter <= geom.n_a.min(geom.n_b));
    assert!(geom.conflicts <= geom.inter);
    let coords = coords(base);
    let total = coords.len();
    assert!(geom.n_a + geom.n_b - geom.inter <= total);
    let mut used = vec![false; total];
    let mut shared = Vec::new();
    let mut only_a = Vec::new();
    let mut only_b = Vec::new();
    pick_unique(total, geom.inter, seed, &mut used, &mut shared);
    pick_unique(total, geom.n_a - geom.inter, seed, &mut used, &mut only_a);
    pick_unique(total, geom.n_b - geom.inter, seed, &mut used, &mut only_b);

    let mut ed_a = Vec::new();
    let mut ed_b = Vec::new();
    for (pos, &idx) in shared.iter().enumerate() {
        let c = coords[idx];
        let cur = trit_at(base, c);
        let (a, b) = two_targets(cur);
        if pos < geom.conflicts {
            let first = random_target(base, c, seed);
            let second = if first == a { b } else { a };
            ed_a.push((c, first));
            ed_b.push((c, second));
        } else {
            let same = random_target(base, c, seed);
            ed_a.push((c, same));
            ed_b.push((c, same));
        }
    }
    for idx in only_a {
        let c = coords[idx];
        ed_a.push((c, random_target(base, c, seed)));
    }
    for idx in only_b {
        let c = coords[idx];
        ed_b.push((c, random_target(base, c, seed)));
    }
    let tuned_a = apply_edits(base, &ed_a);
    let tuned_b = apply_edits(base, &ed_b);
    let tv_a = TaskVector::between(base, &tuned_a).expect("same arch");
    let tv_b = TaskVector::between(base, &tuned_b).expect("same arch");
    (tv_a, tv_b, tuned_a, tuned_b)
}

fn pattern(index: usize) -> Vec<Trit> {
    (0..4)
        .map(|bit| {
            if (index >> bit) & 1 == 1 {
                Trit::Pos
            } else {
                Trit::Neg
            }
        })
        .collect()
}

fn truth_table(net: &Net) -> Vec<bool> {
    (0..PATTERNS)
        .map(|i| net.forward(&pattern(i)).expect("forward")[0] == Trit::Pos)
        .collect()
}

fn hamming_distance(a: &[bool], b: &[bool]) -> f64 {
    a.iter().zip(b).filter(|(x, y)| x != y).count() as f64 / a.len().max(1) as f64
}

fn accuracy_to(merged: &Net, target: &[bool]) -> f64 {
    let table = truth_table(merged);
    table.iter().zip(target).filter(|(a, b)| a == b).count() as f64 / target.len().max(1) as f64
}

fn mean(xs: &[f64]) -> f64 {
    xs.iter().sum::<f64>() / xs.len().max(1) as f64
}

fn slope_intercept(xs: &[f64], ys: &[f64]) -> (f64, f64) {
    let mx = mean(xs);
    let my = mean(ys);
    let mut cov = 0.0;
    let mut var = 0.0;
    for (x, y) in xs.iter().zip(ys) {
        cov += (x - mx) * (y - my);
        var += (x - mx).powi(2);
    }
    let slope = if var > 0.0 { cov / var } else { 0.0 };
    (slope, my - slope * mx)
}

fn ci95(values: &[f64]) -> (f64, f64, f64) {
    let m = mean(values);
    if values.len() < 2 {
        return (m, m, m);
    }
    let var = values.iter().map(|v| (v - m).powi(2)).sum::<f64>() / (values.len() - 1) as f64;
    let se = (var / values.len() as f64).sqrt();
    let t = if values.len() == SEEDS { 2.365 } else { 1.96 };
    (m, m - t * se, m + t * se)
}

fn run_geometry(geom: Geometry) {
    let mut all = Vec::new();
    let mut seed_low = Vec::new();
    let mut seed_high = Vec::new();
    let mut seed_delta = Vec::new();
    let mut seed_slope = Vec::new();
    let mut seed_corr = Vec::new();

    for seed_index in 0..SEEDS {
        let base =
            Net::random(&[4, 16, 1], 0xE35E_0000 ^ seed_index as u64 * 4099).expect("random base");
        let mut recs = Vec::with_capacity(TRIALS);
        let mut rseed = 0xE35E_9000_u64 ^ (seed_index as u64) * 131_071;
        for _ in 0..TRIALS {
            let (tv_a, tv_b, tuned_a, tuned_b) = fixed_geometry_pair(&base, geom, &mut rseed);
            let ta = truth_table(&tuned_a);
            let tb = truth_table(&tuned_b);
            let sem_dist = hamming_distance(&ta, &tb);
            let merged = merge_tasks(&base, &[tv_a.clone(), tv_b.clone()]).expect("merge");
            let min_acc = accuracy_to(&merged, &ta).min(accuracy_to(&merged, &tb));
            let min_sat = min_satisfied(&base, &merged, &tv_a, &tv_b);
            recs.push(Rec {
                sem_dist,
                min_acc,
                min_sat,
            });
        }
        let xs: Vec<f64> = recs.iter().map(|r| r.sem_dist).collect();
        let ys: Vec<f64> = recs.iter().map(|r| r.min_acc).collect();
        let corr = pearson(&xs, &ys);
        let (slope, _) = slope_intercept(&xs, &ys);
        seed_corr.push(corr);
        seed_slope.push(slope);

        let mut sorted = recs.clone();
        sorted.sort_by(|a, b| a.sem_dist.partial_cmp(&b.sem_dist).expect("finite"));
        let q = (sorted.len() / 4).max(1);
        let low = mean(&sorted[..q].iter().map(|r| r.min_acc).collect::<Vec<_>>());
        let high = mean(
            &sorted[sorted.len() - q..]
                .iter()
                .map(|r| r.min_acc)
                .collect::<Vec<_>>(),
        );
        seed_low.push(low);
        seed_high.push(high);
        seed_delta.push(high - low);
        all.extend(recs);
    }

    let xs: Vec<f64> = all.iter().map(|r| r.sem_dist).collect();
    let ys: Vec<f64> = all.iter().map(|r| r.min_acc).collect();
    let sats: Vec<f64> = all.iter().map(|r| r.min_sat).collect();
    let corr = pearson(&xs, &ys);
    let (slope, intercept) = slope_intercept(&xs, &ys);
    let r2 = corr * corr;
    let sem_mean = mean(&xs);
    let sem_min = xs.iter().copied().fold(f64::INFINITY, f64::min);
    let sem_max = xs.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    let acc_mean = mean(&ys);
    let sat_mean = mean(&sats);
    let (dmean, dlo, dhi) = ci95(&seed_delta);
    let (lmean, _, _) = ci95(&seed_low);
    let (hmean, _, _) = ci95(&seed_high);
    let (smean, slo, shi) = ci95(&seed_slope);
    let (cmean, clo, chi) = ci95(&seed_corr);

    println!(
        "  geom={} n_a={} n_b={} inter={} conflicts={}: pairs={} sem_dist_mean={sem_mean:.3} range=[{sem_min:.3},{sem_max:.3}] min_acc_mean={acc_mean:.3} min_sat_mean={sat_mean:.3}",
        geom.name,
        geom.n_a,
        geom.n_b,
        geom.inter,
        geom.conflicts,
        all.len()
    );
    println!(
        "    regression min_acc~sem_dist: slope={slope:.3} intercept={intercept:.3} R2={r2:.3} corr={corr:.3} | seed_ci95 slope={smean:.3} [{slo:.3},{shi:.3}] corr={cmean:.3} [{clo:.3},{chi:.3}]"
    );
    println!(
        "    quartiles: low_sem_acc={lmean:.3} high_sem_acc={hmean:.3} high-low={dmean:.3} [{dlo:.3},{dhi:.3}]"
    );
}

pub fn run() {
    println!(
        "E3 semantic distance control (fixed edit geometry, random edit-defined 16-bit truth tables; {SEEDS} seeds x {TRIALS} pairs/geom)"
    );
    for &geom in GEOMS {
        run_geometry(geom);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fixed_geometry_pair_matches_requested_geometry() {
        let base = Net::random(&[4, 16, 1], 0x1234).expect("base");
        let geom = Geometry {
            name: "t",
            n_a: 8,
            n_b: 9,
            inter: 3,
            conflicts: 2,
        };
        let mut seed = 77u64;
        let (a, b, _, _) = fixed_geometry_pair(&base, geom, &mut seed);
        let ea = super::super::edit_map(&a);
        let eb = super::super::edit_map(&b);
        assert_eq!(ea.len(), 8);
        assert_eq!(eb.len(), 9);
        let inter = ea.keys().filter(|k| eb.contains_key(*k)).count();
        let conflicts = ea
            .iter()
            .filter(|(k, v)| eb.get(*k).is_some_and(|v2| v2 != *v))
            .count();
        assert_eq!(inter, 3);
        assert_eq!(conflicts, 2);
    }

    #[test]
    fn hamming_distance_is_bounded_and_endpointed() {
        let a = [true, false, true, false];
        assert_eq!(hamming_distance(&a, &a), 0.0);
        let b = [false, true, false, true];
        assert_eq!(hamming_distance(&a, &b), 1.0);
        assert!((hamming_distance(&a, &[true, true, true, false]) - 0.25).abs() < 1e-12);
    }
}
