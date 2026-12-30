use super::mod3_parity::mod3_search::{Instance, MAX_N, State, Tree};
use std::collections::HashMap;

// One representative per nonzero query-mask orbit under color-preserving local
// affine trit permutations and coordinate permutations (n=5, verified in docs).
pub(crate) fn root_reps(n: usize, residue: usize) -> &'static [u16] {
    if n == 5 {
        if residue == 1 {
            &[1, 5, 21, 85, 341, 343]
        } else {
            &[1, 5, 21, 85, 341, 342]
        }
    } else {
        &[]
    }
}

pub(super) fn separable(instance: &Instance, state: State) -> Option<Tree> {
    let yes = state.intersect(instance.colors[1]);
    let no = state.without(yes);
    if yes.is_empty() || no.is_empty() {
        return None;
    }
    let mut ys = [0u16; 243];
    let mut ns = [0u16; 243];
    let mut yn = 0;
    let mut nn = 0;
    for (wi, word) in yes.0.into_iter().enumerate() {
        let mut bits = word;
        while bits != 0 {
            let idx = wi * 64 + bits.trailing_zeros() as usize;
            if idx < instance.inputs.len() {
                ys[yn] = instance.inputs[idx].0;
                yn += 1;
            }
            bits &= bits - 1;
        }
    }
    for (wi, word) in no.0.into_iter().enumerate() {
        let mut bits = word;
        while bits != 0 {
            let idx = wi * 64 + bits.trailing_zeros() as usize;
            if idx < instance.inputs.len() {
                ns[nn] = instance.inputs[idx].0;
                nn += 1;
            }
            bits &= bits - 1;
        }
    }
    let width = 2 * instance.n;
    let mut basis = [0u16; 2 * MAX_N];
    let mut rhs = [false; 2 * MAX_N];
    for &y in &ys[..yn] {
        for &z in &ns[..nn] {
            let mut vector = y ^ z;
            let mut value = true;
            let mut pivoted = false;
            for p in (0..width).rev() {
                if vector & (1 << p) == 0 {
                    continue;
                }
                if basis[p] != 0 {
                    vector ^= basis[p];
                    value ^= rhs[p];
                } else {
                    basis[p] = vector;
                    rhs[p] = value;
                    pivoted = true;
                    break;
                }
            }
            if !pivoted && value {
                return None;
            }
        }
    }
    let mut mask = 0u16;
    for p in 0..width {
        if basis[p] == 0 {
            continue;
        }
        let mut value = rhs[p];
        for q in 0..p {
            if basis[p] & (1 << q) != 0 && mask & (1 << q) != 0 {
                value = !value;
            }
        }
        if value {
            mask |= 1 << p;
        }
    }
    if mask == 0 {
        return None;
    }
    let a = state.intersect(instance.cuts[usize::from(mask) - 1].1);
    let b = state.without(a);
    let (ca, ma) = instance.majority(a);
    let (cb, mb) = instance.majority(b);
    if a.is_empty() || b.is_empty() || ca != a.count() || cb != b.count() {
        return None;
    }
    Some(Tree::Query(
        mask,
        Box::new(Tree::Leaf(ma)),
        Box::new(Tree::Leaf(mb)),
    ))
}

pub(super) fn feasible_root(
    instance: &Instance,
    all: State,
    depth: u32,
    residue: usize,
    memo: &mut HashMap<(State, u32), Option<Tree>>,
) -> Option<Tree> {
    let history = Some([0; MAX_N]);
    root_reps(instance.n, residue).iter().find_map(|&mask| {
        let branch = all.intersect(instance.cuts[usize::from(mask) - 1].1);
        let other = all.without(branch);
        let next = Instance::advance(history, mask);
        let left = super::feasible(instance, branch, depth, next, memo)?;
        let right = super::feasible(instance, other, depth, next, memo)?;
        Some(Tree::Query(mask, Box::new(left), Box::new(right)))
    })
}

pub(super) fn protocol(
    n: usize,
    i: usize,
    c: usize,
    hidden: u16,
    phase: bool,
    residue: usize,
) -> Tree {
    if i == n {
        let no = Tree::Leaf(usize::from(c % 3 == residue));
        let yes = Tree::Leaf(usize::from((c + 1) % 3 == residue));
        return if phase {
            Tree::Query(hidden, Box::new(no), Box::new(yes))
        } else {
            Tree::Query(hidden, Box::new(yes), Box::new(no))
        };
    }
    let mask = hidden ^ (1 << (2 * i));
    let yes = protocol(n, i + 1, c, 2 << (2 * i), true, residue);
    let no = protocol(n, i + 1, (c + 2) % 3, 3 << (2 * i), true, residue);
    if phase {
        Tree::Query(mask, Box::new(no), Box::new(yes))
    } else {
        Tree::Query(mask, Box::new(yes), Box::new(no))
    }
}

#[cfg(test)]
mod tests {
    use super::super::optimal_classifier;

    #[test]
    fn five_trit_classifier_requires_six_queries() {
        for residue in 0..3 {
            assert_eq!(optimal_classifier(5, residue).0, 6);
        }
    }
}
