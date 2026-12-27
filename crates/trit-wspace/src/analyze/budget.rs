//! 点编辑组合预算：同坐标候选互斥，合法组合数要先扣除同坐标对。

use std::collections::BTreeMap;

use crate::edit::Edit;

fn groups(candidates: &[Edit]) -> BTreeMap<(usize, usize, usize), usize> {
    let mut groups = BTreeMap::new();
    for edit in candidates {
        let key = match *edit {
            Edit::SetTrit {
                layer, row, col, ..
            } => (layer, row, col),
            Edit::SetBias { layer, row, .. } => (layer, row, usize::MAX),
            _ => (usize::MAX, usize::MAX, usize::MAX),
        };
        *groups.entry(key).or_insert(0usize) += 1;
    }
    groups
}

fn pick2(count: usize) -> usize {
    count.saturating_mul(count.saturating_sub(1)) / 2
}

pub(super) fn pair_count(candidates: &[Edit]) -> usize {
    let total = pick2(candidates.len());
    let same = groups(candidates).values().map(|&g| pick2(g)).sum();
    total.saturating_sub(same)
}

pub(super) fn triple_count(candidates: &[Edit]) -> usize {
    let mut ways = [1usize, 0, 0, 0];
    for size in groups(candidates).values() {
        for picked in (1..=3).rev() {
            ways[picked] = ways[picked].saturating_add(ways[picked - 1].saturating_mul(*size));
        }
    }
    ways[3]
}
