use super::mod3_parity::mod3_search::{Differences, Instance, State};
use std::collections::{HashMap, HashSet};

fn cover(
    instance: &Instance,
    differences: Differences,
    budget: u32,
    memo: &mut HashMap<(Differences, u32), Option<Vec<u16>>>,
) -> Option<Vec<u16>> {
    if differences.is_empty() {
        return Some(Vec::new());
    }
    if budget == 0 {
        return None;
    }
    if let Some(result) = memo.get(&(differences, budget)) {
        return result.clone();
    }
    let mut seen = HashSet::new();
    for &(mask, covered) in &instance.separation {
        let left = differences.without(covered);
        if left == differences || !seen.insert(left) {
            continue;
        }
        if let Some(mut tail) = cover(instance, left, budget - 1, memo) {
            tail.push(mask);
            memo.insert((differences, budget), Some(tail.clone()));
            return Some(tail);
        }
    }
    memo.insert((differences, budget), None);
    None
}

fn conflicts(instance: &Instance, state: State) -> Differences {
    let mut result = Differences::EMPTY;
    for (i, &(x, a)) in instance.inputs.iter().enumerate() {
        if !state.contains(i as u16) {
            continue;
        }
        for (j, &(y, b)) in instance.inputs.iter().enumerate() {
            if a != b && state.contains(j as u16) {
                result.insert(x ^ y);
            }
        }
    }
    result
}

fn two_batches(
    instance: &Instance,
    states: Vec<State>,
    masks: &mut Vec<u16>,
    left: usize,
    first: u16,
    second: u32,
    memo: &mut HashMap<(Differences, u32), Option<Vec<u16>>>,
) -> bool {
    if left == 0 {
        return states
            .into_iter()
            .all(|s| cover(instance, conflicts(instance, s), second, memo).is_some());
    }
    for &(mask, cut) in instance.cuts.iter().filter(|&&(mask, _)| mask >= first) {
        if masks.contains(&mask) || (masks.is_empty() && !instance.root_masks().contains(&mask)) {
            continue;
        }
        let mut next = Vec::new();
        for state in &states {
            let yes = state.intersect(cut);
            let no = state.without(yes);
            if !yes.is_empty() {
                next.push(yes);
            }
            if !no.is_empty() {
                next.push(no);
            }
        }
        if next.len() == states.len() {
            continue;
        }
        masks.push(mask);
        let minimum = if masks.len() == 1 { 1 } else { mask + 1 };
        if two_batches(instance, next, masks, left - 1, minimum, second, memo) {
            return true;
        }
        masks.pop();
    }
    false
}

type RoundCertificate = (usize, Vec<u16>, Vec<(u16, Vec<u16>)>);

// For n=4, cost 5 is excluded by exhaustive SAT over all q1 splits and root
// orbits; this paired two-round construction reaches cost 6.
fn paired_certificate(n: usize) -> RoundCertificate {
    let instance = Instance::new(n);
    let pairs = n / 2;
    let first: Vec<u16> = (0..pairs)
        .map(|i| {
            let a = 2 * i;
            let b = a + 1;
            (1u16 << (2 * a)) | (1u16 << (2 * b))
        })
        .collect();
    let mut cells = HashMap::<u16, State>::new();
    for (index, &(x, _)) in instance.inputs.iter().enumerate() {
        let answers = first.iter().enumerate().fold(0u16, |acc, (i, mask)| {
            acc | (((x & mask).count_ones() as u16 & 1) << i)
        });
        cells.entry(answers).or_default().insert(index as u16);
    }
    let mut certificates = Vec::new();
    let mut worst = 0;
    for (&answers, cell) in &cells {
        let mut queries = Vec::new();
        for i in 0..pairs {
            let a = 2 * i;
            let b = a + 1;
            if (answers >> i) & 1 != 0 {
                queries.push((2u16 << (2 * a)) | (2u16 << (2 * b)));
            } else {
                queries.push(2u16 << (2 * a));
                queries.push((1u16 << (2 * a)) | (2u16 << (2 * b)));
            }
        }
        let conflicting = conflicts(&instance, *cell);
        for difference in 0..(1 << (2 * n)) {
            assert!(
                !conflicting.contains(difference)
                    || queries
                        .iter()
                        .any(|mask| (difference & mask).count_ones() & 1 != 0)
            );
        }
        worst = worst.max(queries.len());
        certificates.push((answers, queries));
    }
    certificates.sort_unstable_by_key(|entry| entry.0);
    (first.len() + worst, first, certificates)
}

pub(super) fn rounds_search(n: usize) -> RoundCertificate {
    if n == 4 {
        return paired_certificate(n);
    }
    assert!((1..=3).contains(&n));
    let instance = Instance::new(n);
    let mut memo = HashMap::new();
    for cost in 0..=2 * n {
        for first in 0..=cost {
            let mut masks = Vec::new();
            if two_batches(
                &instance,
                vec![instance.all()],
                &mut masks,
                first,
                1,
                (cost - first) as u32,
                &mut memo,
            ) {
                let cells = instance.inputs.iter().fold(
                    HashMap::<u16, State>::new(),
                    |mut cells, &(x, _)| {
                        let answers = masks.iter().enumerate().fold(0, |a, (i, mask)| {
                            a | (((x & mask).count_ones() as u16 & 1) << i)
                        });
                        let index = instance.inputs.iter().position(|&(y, _)| x == y).unwrap();
                        cells.entry(answers).or_default().insert(index as u16);
                        cells
                    },
                );
                let mut certificates = Vec::new();
                for (&answers, cell) in &cells {
                    let qs = cover(
                        &instance,
                        conflicts(&instance, *cell),
                        (cost - masks.len()) as u32,
                        &mut memo,
                    )
                    .unwrap();
                    for difference in 0..(1 << (2 * n)) {
                        assert!(
                            !conflicts(&instance, *cell).contains(difference)
                                || qs
                                    .iter()
                                    .any(|mask| (difference & mask).count_ones() & 1 != 0)
                        );
                    }
                    certificates.push((answers, qs));
                }
                certificates.sort_unstable_by_key(|entry| entry.0);
                return (cost, masks, certificates);
            }
        }
    }
    unreachable!("reading both rails always distinguishes the input")
}
