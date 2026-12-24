//! 同稀疏度随机编辑与“支集/冲突数匹配”随机编辑对照。

use trit_wspace::Trit;
use trit_wspace::edit::{Edit, Patch};
use trit_wspace::net::Net;
use trit_wspace::task::TaskVector;

use super::super::two_targets;
use crate::latent::util::next_unit;

type Coord = (usize, usize, usize);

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
    let mut guard = 0usize;
    let start = out.len();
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

fn apply_edits(base: &Net, edits: &[(Coord, Trit)]) -> TaskVector {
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
    TaskVector::between(base, &tuned).expect("same arch")
}

pub(super) fn random_task(base: &Net, edit_count: usize, seed: &mut u64) -> TaskVector {
    let coords = coords(base);
    let mut used = vec![false; coords.len()];
    let mut chosen = Vec::new();
    pick_unique(coords.len(), edit_count, seed, &mut used, &mut chosen);
    let edits: Vec<(Coord, Trit)> = chosen
        .into_iter()
        .map(|idx| {
            let c = coords[idx];
            (c, random_target(base, c, seed))
        })
        .collect();
    apply_edits(base, &edits)
}

/// 生成一对随机任务向量：各编辑数、支集交集 `inter` 与冲突数 `conflicts`
/// 都与被对照的真实任务对一致。
pub(super) fn matched_pair(
    base: &Net,
    n_a: usize,
    n_b: usize,
    inter: usize,
    conflicts: usize,
    seed: &mut u64,
) -> (TaskVector, TaskVector) {
    assert!(inter <= n_a.min(n_b), "overlap exceeds smaller edit count");
    assert!(conflicts <= inter, "conflicts exceed overlap");
    let coords = coords(base);
    let total = coords.len();
    assert!(n_a + n_b - inter <= total, "pair exceeds coord space");
    let mut used = vec![false; total];
    let mut shared = Vec::new();
    let mut only_a = Vec::new();
    let mut only_b = Vec::new();
    pick_unique(total, inter, seed, &mut used, &mut shared);
    pick_unique(total, n_a - inter, seed, &mut used, &mut only_a);
    pick_unique(total, n_b - inter, seed, &mut used, &mut only_b);

    let mut ed_a = Vec::new();
    let mut ed_b = Vec::new();
    for (pos, &idx) in shared.iter().enumerate() {
        let c = coords[idx];
        let cur = trit_at(base, c);
        let (a, b) = two_targets(cur);
        if pos < conflicts {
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
    (apply_edits(base, &ed_a), apply_edits(base, &ed_b))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::BTreeMap;

    fn edits(tv: &TaskVector) -> BTreeMap<(usize, usize, usize), i8> {
        let mut out = BTreeMap::new();
        for edit in tv.edits() {
            if let Edit::SetTrit {
                layer,
                row,
                col,
                to,
            } = edit
            {
                out.insert((*layer, *row, *col), to.to_i8());
            }
        }
        out
    }

    #[test]
    fn matched_pair_hits_requested_support_and_conflicts() {
        let base = Net::random(&[4, 16, 16, 1], 0xE3_1234).expect("base");
        let mut seed = 9u64;
        let (a, b) = matched_pair(&base, 12, 15, 5, 3, &mut seed);
        let ma = edits(&a);
        let mb = edits(&b);
        assert_eq!(ma.len(), 12);
        assert_eq!(mb.len(), 15);
        let inter = ma.keys().filter(|k| mb.contains_key(*k)).count();
        let conflicts = ma
            .iter()
            .filter(|(k, v)| mb.get(*k).is_some_and(|v2| v2 != *v))
            .count();
        assert_eq!(inter, 5);
        assert_eq!(conflicts, 3);
    }
}
