use super::mod3_classifier::{optimal_classifier, roots::root_reps};
use super::mod3_parity::mod3_search::{Instance, MAX_N, State, Tree};

#[derive(Clone, Copy)]
struct Key([u64; 4]);

impl Key {
    fn new(state: State, depth: u32) -> Self {
        let mut words = state.0;
        words[3] |= u64::from(depth) << 51;
        Self(words)
    }
    fn is_empty(self) -> bool {
        self.0 == [0; 4]
    }
}

fn mix(mut value: u64) -> u64 {
    value ^= value >> 30;
    value = value.wrapping_mul(0xbf58_476d_1ce4_e5b9);
    value ^= value >> 27;
    value = value.wrapping_mul(0x94d0_49bb_1331_11eb);
    value ^ (value >> 31)
}

fn hash_key(key: &Key) -> usize {
    let mut h = mix(key.0[0]);
    h ^= mix(key.0[1] ^ 0x9e37_79b9_7f4a_7c15);
    h ^= mix(key.0[2] ^ 0x243f_6a88_85a3_08d3);
    h ^= mix(key.0[3] ^ 0x1319_8a2e_0370_7344);
    mix(h) as usize
}

struct FastMemo {
    keys: Vec<Key>,
    vals: Vec<u16>,
    mask: usize,
    used: usize,
}

impl FastMemo {
    fn new(power: u32) -> Self {
        let cap = 1usize << power;
        Self {
            keys: vec![Key([0; 4]); cap],
            vals: vec![0; cap],
            mask: cap - 1,
            used: 0,
        }
    }
    fn get(&self, key: &Key) -> Option<u16> {
        let mut slot = hash_key(key) & self.mask;
        loop {
            let cur = self.keys[slot];
            if cur.is_empty() {
                return None;
            }
            if cur.0 == key.0 {
                return Some(self.vals[slot]);
            }
            slot = (slot + 1) & self.mask;
        }
    }
    fn put(&mut self, key: Key, value: u16) {
        if (self.used + 1) * 10 >= self.keys.len() * 7 {
            self.grow();
        }
        let mut slot = hash_key(&key) & self.mask;
        loop {
            let cur = self.keys[slot];
            if cur.is_empty() {
                self.keys[slot] = key;
                self.vals[slot] = value;
                self.used += 1;
                return;
            }
            if cur.0 == key.0 {
                self.vals[slot] = value;
                return;
            }
            slot = (slot + 1) & self.mask;
        }
    }
    fn grow(&mut self) {
        let cap = self.keys.len() * 2;
        let mask = cap - 1;
        let mut keys = vec![Key([0; 4]); cap];
        let mut vals = vec![0u16; cap];
        for (index, key) in self.keys.iter().copied().enumerate() {
            if key.is_empty() {
                continue;
            }
            let mut slot = hash_key(&key) & mask;
            while !keys[slot].is_empty() {
                slot = (slot + 1) & mask;
            }
            keys[slot] = key;
            vals[slot] = self.vals[index];
        }
        self.keys = keys;
        self.vals = vals;
        self.mask = mask;
    }
}

struct MaskBuf {
    items: [u16; 1024],
    len: usize,
}

fn gen_masks(history: [u32; MAX_N], n: usize, out: &mut MaskBuf) {
    let mut tmp = [0u16; 1024];
    let mut len = 1usize;
    for i in 0..n {
        let same = (0..i).rev().find(|&j| history[i] == history[j]);
        let old = len;
        for k in 0..old {
            let prefix = tmp[k];
            let limit = same.map_or(3, |j| (prefix >> (2 * j)) & 3);
            for local in 1..=limit {
                tmp[len] = prefix | (local << (2 * i));
                len += 1;
            }
        }
    }
    out.len = len - 1;
    out.items[..out.len].copy_from_slice(&tmp[1..len]);
}

fn advance(mut history: [u32; MAX_N], n: usize, mask: u16) -> [u32; MAX_N] {
    for (i, item) in history.iter_mut().enumerate().take(n) {
        *item = (*item << 2) | u32::from((mask >> (2 * i)) & 3);
    }
    history
}

struct CurveSolver<'a> {
    inst: &'a Instance,
    memo: FastMemo,
}

impl<'a> CurveSolver<'a> {
    fn new(inst: &'a Instance, power: u32) -> Self {
        Self {
            inst,
            memo: FastMemo::new(power),
        }
    }

    fn best_value(&mut self, state: State, depth: u32, history: [u32; MAX_N]) -> u16 {
        let (maj, _) = self.inst.majority(state);
        let size = state.count();
        if depth == 0 || maj == size {
            return maj as u16;
        }
        let key = Key::new(state, depth);
        if let Some(value) = self.memo.get(&key) {
            return value;
        }
        let mut masks = MaskBuf {
            items: [0; 1024],
            len: 0,
        };
        gen_masks(history, self.inst.n, &mut masks);
        let mut best = maj as u16;
        if depth == 1 {
            let yes = state.intersect(self.inst.colors[1]);
            let total_yes = yes.count();
            let total_no = size - total_yes;
            for &mask in &masks.items[..masks.len] {
                let cut = self.inst.cuts[usize::from(mask) - 1].1;
                let a = state.intersect(cut);
                let ca = a.count();
                if ca == 0 || ca == size {
                    continue;
                }
                let ya = a.intersect(self.inst.colors[1]).count();
                let na = ca - ya;
                let yb = total_yes - ya;
                let nb = total_no - na;
                let hits = (ya.max(na) + yb.max(nb)) as u16;
                if hits > best {
                    best = hits;
                    if best == size as u16 {
                        break;
                    }
                }
            }
        } else {
            for &mask in &masks.items[..masks.len] {
                let cut = self.inst.cuts[usize::from(mask) - 1].1;
                let a = state.intersect(cut);
                if a.is_empty() || a.count() == size {
                    continue;
                }
                let b = state.without(a);
                let next = advance(history, self.inst.n, mask);
                let hits =
                    self.best_value(a, depth - 1, next) + self.best_value(b, depth - 1, next);
                if hits > best {
                    best = hits;
                    if best == size as u16 {
                        break;
                    }
                }
            }
        }
        self.memo.put(key, best);
        best
    }

    fn witness_value(&mut self, state: State, depth: u32, history: [u32; MAX_N]) -> Tree {
        let (maj, color) = self.inst.majority(state);
        let best = self.best_value(state, depth, history);
        if best == maj as u16 {
            return Tree::Leaf(color);
        }
        let mut masks = MaskBuf {
            items: [0; 1024],
            len: 0,
        };
        gen_masks(history, self.inst.n, &mut masks);
        for &mask in &masks.items[..masks.len] {
            let cut = self.inst.cuts[usize::from(mask) - 1].1;
            let a = state.intersect(cut);
            if a.is_empty() || a.count() == state.count() {
                continue;
            }
            let b = state.without(a);
            let next = advance(history, self.inst.n, mask);
            let hits = if depth == 1 {
                (self.inst.majority(a).0 + self.inst.majority(b).0) as u16
            } else {
                self.best_value(a, depth - 1, next) + self.best_value(b, depth - 1, next)
            };
            if hits == best {
                return Tree::Query(
                    mask,
                    Box::new(self.witness_value(a, depth - 1, next)),
                    Box::new(self.witness_value(b, depth - 1, next)),
                );
            }
        }
        unreachable!("the exact recurrence must have a maximizing query")
    }

    fn best_root(&mut self, all: State, depth: u32, history: [u32; MAX_N], residue: usize) -> u16 {
        let (maj, _) = self.inst.majority(all);
        let size = all.count();
        if depth == 0 || maj == size {
            return maj as u16;
        }
        if self.inst.n != 5 {
            return self.best_value(all, depth, history);
        }
        let mut best = maj as u16;
        for &mask in root_reps(5, residue) {
            let a = all.intersect(self.inst.cuts[usize::from(mask) - 1].1);
            let b = all.without(a);
            let next = advance(history, 5, mask);
            let hits = self.best_value(a, depth - 1, next) + self.best_value(b, depth - 1, next);
            if hits > best {
                best = hits;
                if best == size as u16 {
                    break;
                }
            }
        }
        best
    }

    fn witness_root(
        &mut self,
        all: State,
        depth: u32,
        history: [u32; MAX_N],
        residue: usize,
    ) -> Tree {
        let best = self.best_root(all, depth, history, residue);
        let (maj, color) = self.inst.majority(all);
        if best == maj as u16 {
            return Tree::Leaf(color);
        }
        if self.inst.n != 5 {
            return self.witness_value(all, depth, history);
        }
        for &mask in root_reps(5, residue) {
            let a = all.intersect(self.inst.cuts[usize::from(mask) - 1].1);
            let b = all.without(a);
            let next = advance(history, 5, mask);
            let hits = self.best_value(a, depth - 1, next) + self.best_value(b, depth - 1, next);
            if hits == best {
                return Tree::Query(
                    mask,
                    Box::new(self.witness_value(a, depth - 1, next)),
                    Box::new(self.witness_value(b, depth - 1, next)),
                );
            }
        }
        unreachable!("root representative must attain the optimum")
    }
}

fn depth_five(inst: &Instance, all: State, residue: usize) -> (u32, Tree) {
    let depth = 5u32;
    let history = [0u32; MAX_N];
    let lead = inst.majority(all);
    let results: Vec<(u16, Tree)> = std::thread::scope(|scope| {
        let handles: Vec<_> = root_reps(5, residue)
            .iter()
            .map(|&mask| {
                scope.spawn(move || {
                    let mut solver = CurveSolver::new(inst, 23);
                    let a = all.intersect(inst.cuts[usize::from(mask) - 1].1);
                    let b = all.without(a);
                    let next = advance(history, 5, mask);
                    let hits = solver.best_value(a, depth - 1, next)
                        + solver.best_value(b, depth - 1, next);
                    let tree = Tree::Query(
                        mask,
                        Box::new(solver.witness_value(a, depth - 1, next)),
                        Box::new(solver.witness_value(b, depth - 1, next)),
                    );
                    (hits, tree)
                })
            })
            .collect();
        handles
            .into_iter()
            .map(|handle| handle.join().unwrap())
            .collect()
    });
    let mut best = lead.0 as u16;
    let mut winning = Tree::Leaf(lead.1);
    for (hits, tree) in results {
        if hits > best {
            best = hits;
            winning = tree;
        }
    }
    (u32::from(best), winning)
}

pub(super) fn classify(n: usize, residue: usize) -> (Vec<u32>, Vec<String>) {
    let mut inst = Instance::new(n);
    let all = inst.all();
    let yes = inst.colors[residue];
    inst.colors = [all.without(yes), yes, State::EMPTY];
    for (_, color) in &mut inst.inputs {
        *color = usize::from(*color == residue);
    }
    inst.boolean = true;
    let mut hits = Vec::new();
    let mut certificates = Vec::new();
    let stop = if n == 5 { 4 } else { n as u32 + 1 };
    {
        let mut solver = CurveSolver::new(&inst, 20);
        let history = [0u32; MAX_N];
        for depth in 0..=stop {
            let correct = solver.best_root(all, depth, history, residue);
            let tree = solver.witness_root(all, depth, history, residue);
            assert!(u32::from(correct) == count_hits(&inst, &tree));
            assert!(tree.depth() <= depth);
            hits.push(u32::from(correct));
            certificates.push(tree.certificate());
            if u32::from(correct) == all.count() {
                break;
            }
        }
    }
    if n == 5 && hits.last() != Some(&all.count()) {
        let (correct, tree) = depth_five(&inst, all, residue);
        assert_eq!(correct, count_hits(&inst, &tree));
        assert!(tree.depth() <= 5);
        hits.push(correct);
        certificates.push(tree.certificate());
    }
    if n == 5 && hits.last() != Some(&all.count()) {
        let (depth, tree) = optimal_classifier(5, residue);
        assert_eq!(depth, 6);
        assert_eq!(count_hits(&inst, &tree), all.count());
        assert!(tree.depth() <= 6);
        hits.push(all.count());
        certificates.push(tree.certificate());
    }
    assert_eq!(hits.last(), Some(&all.count()));
    (hits, certificates)
}

fn count_hits(inst: &Instance, tree: &Tree) -> u32 {
    inst.inputs
        .iter()
        .filter(|&&(input, color)| tree.run(input) == color)
        .count() as u32
}
