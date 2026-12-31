//! Exhaustive lower-bound enumeration for the 24-round `k3_chain` block.
//!
//! Model: the initial value set holds `x, y, z` and the constants `N, Z, P`.
//! Each paid step picks an unordered pair (a value may pair with itself) from
//! the current set and applies one of the five binary operations; a result
//! already in the set leaves the state unchanged, otherwise it is added.
//! States are merged by their whole available-value set. After three steps a
//! closure pass checks which of the four round-24 outputs can still be built
//! directly from the available values.

use std::collections::{HashMap, HashSet};

use super::super::word::Trit;
use super::{BinOp, Column, K3_ROUNDS, k3_inputs, k3_targets};

const LAYERS: usize = 4;

/// One row of the per-step layer table.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LayerRow {
    /// New paid operations represented by this layer (0 for the initial set).
    pub new_values: usize,
    /// Distinct available-value sets after exactly this many steps.
    pub states: usize,
    /// Distinct functions reachable in at most this many steps, including the
    /// six initial values.
    pub functions: usize,
    /// How many of the four outputs are among those reachable functions.
    pub target_hits: usize,
}

/// Outcome of the exhaustive search.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BoundReport {
    /// Layer 0 is the initial value set; layers 1..=3 are the paid steps.
    pub layers: [LayerRow; LAYERS],
    /// Three-step states whose closure reaches exactly this set of outputs.
    /// Bit 0 = `r0`, bit 1 = `r3`, bit 2 = `r4`, bit 3 = `r5`.
    pub closure_by_mask: [usize; 16],
    /// Distinct unordered input pairs over all three-step states.
    pub distinct_pairs: usize,
    /// Candidate evaluations: `distinct_pairs × 5`.
    pub pair_evaluations: usize,
    /// Distinct pairs that directly yield at least one target function.
    pub target_pairs: usize,
    /// Three-step states that contain at least one such target pair.
    pub states_hit_by_target_pairs: usize,
}

fn column_key(column: Column) -> u64 {
    let (pos, neg) = column.bits();
    u64::from(pos) | (u64::from(neg) << 27)
}

struct Pool {
    columns: Vec<Column>,
    ids: HashMap<u64, u16>,
}

impl Pool {
    fn new() -> Self {
        Self {
            columns: Vec::new(),
            ids: HashMap::new(),
        }
    }

    fn intern(&mut self, column: Column) -> u16 {
        let key = column_key(column);
        if let Some(&id) = self.ids.get(&key) {
            return id;
        }
        let id = u16::try_from(self.columns.len()).expect("function pool fits in u16");
        self.columns.push(column);
        self.ids.insert(key, id);
        id
    }

    fn column(&self, id: u16) -> Column {
        self.columns[usize::from(id)]
    }

    fn contains(&self, column: Column) -> bool {
        self.ids.contains_key(&column_key(column))
    }
}

fn splat(value: Trit) -> Column {
    Column::from_fn(|_, _, _| value)
}

fn can_build(pool: &Pool, have: &[u16], target: Column) -> bool {
    for (i, &id_a) in have.iter().enumerate() {
        let a = pool.column(id_a);
        for &id_b in &have[i..] {
            let b = pool.column(id_b);
            for op in BinOp::ALL {
                if op.apply(a, b) == target {
                    return true;
                }
            }
        }
    }
    false
}

/// Rebuild the exhaustive search behind the "8 operations are minimal" claim
/// for the five-op straight-line model.
pub fn lower_bound() -> BoundReport {
    let inputs = k3_inputs();
    let targets = k3_targets(K3_ROUNDS);
    let target_columns = [targets.r0, targets.r3, targets.r4, targets.r5];

    let mut pool = Pool::new();
    let mut initial: Vec<u16> = [
        inputs[0],
        inputs[1],
        inputs[2],
        splat(Trit::Neg),
        Column::ZERO,
        splat(Trit::Pos),
    ]
    .into_iter()
    .map(|column| pool.intern(column))
    .collect();
    initial.sort_unstable();
    let mut states: HashSet<Vec<u16>> = HashSet::from([initial]);

    let mut layers = [LayerRow {
        new_values: 0,
        states: 1,
        functions: pool.columns.len(),
        target_hits: 0,
    }; LAYERS];
    layers[0].target_hits = target_columns
        .iter()
        .filter(|&&column| pool.contains(column))
        .count();

    for (depth, layer) in layers.iter_mut().enumerate().skip(1) {
        let mut next: HashSet<Vec<u16>> = HashSet::new();
        for state in &states {
            for i in 0..state.len() {
                for j in i..state.len() {
                    let a = pool.column(state[i]);
                    let b = pool.column(state[j]);
                    for op in BinOp::ALL {
                        let result = op.apply(a, b);
                        let id = match pool.ids.get(&column_key(result)).copied() {
                            Some(id) if state.binary_search(&id).is_ok() => continue,
                            Some(id) => id,
                            None => pool.intern(result),
                        };
                        let mut next_state = state.clone();
                        next_state.push(id);
                        next_state.sort_unstable();
                        next.insert(next_state);
                    }
                }
            }
        }
        states = next;
        *layer = LayerRow {
            new_values: depth,
            states: states.len(),
            functions: pool.columns.len(),
            target_hits: target_columns
                .iter()
                .filter(|&&column| pool.contains(column))
                .count(),
        };
    }

    let target_ids: Vec<u16> = target_columns
        .iter()
        .map(|&column| pool.intern(column))
        .collect();

    let mut closure_by_mask = [0usize; 16];
    let mut pair_keys: HashSet<(u16, u16)> = HashSet::new();
    for state in &states {
        for i in 0..state.len() {
            for j in i..state.len() {
                pair_keys.insert((state[i], state[j]));
            }
        }
        let mut have = state.clone();
        let mut mask = 0u8;
        loop {
            let mut changed = false;
            for (bit, &target_id) in target_ids.iter().enumerate() {
                if have.contains(&target_id) {
                    mask |= 1 << bit;
                    continue;
                }
                if can_build(&pool, &have, pool.column(target_id)) {
                    have.push(target_id);
                    mask |= 1 << bit;
                    changed = true;
                }
            }
            if !changed {
                break;
            }
        }
        closure_by_mask[usize::from(mask)] += 1;
    }

    let mut target_pair_keys: HashSet<(u16, u16)> = HashSet::new();
    for &(i, j) in &pair_keys {
        let a = pool.column(i);
        let b = pool.column(j);
        if BinOp::ALL
            .iter()
            .any(|op| target_columns.contains(&op.apply(a, b)))
        {
            target_pair_keys.insert((i, j));
        }
    }
    let states_hit_by_target_pairs = states
        .iter()
        .filter(|state| {
            (0..state.len())
                .any(|i| (i..state.len()).any(|j| target_pair_keys.contains(&(state[i], state[j]))))
        })
        .count();

    BoundReport {
        layers,
        closure_by_mask,
        distinct_pairs: pair_keys.len(),
        pair_evaluations: pair_keys.len() * BinOp::ALL.len(),
        target_pairs: target_pair_keys.len(),
        states_hit_by_target_pairs,
    }
}
