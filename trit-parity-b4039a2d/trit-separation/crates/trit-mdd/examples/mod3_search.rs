#![forbid(unsafe_code)]
use std::collections::{HashMap, HashSet};
pub const MAX_N: usize = 5;
#[derive(Clone, Copy, Eq, Hash, Ord, PartialEq, PartialOrd)]
pub struct Bits<const WORDS: usize>(pub(crate) [u64; WORDS]);
pub type State = Bits<4>;
pub type Differences = Bits<16>;
impl<const WORDS: usize> Bits<WORDS> {
    pub const EMPTY: Self = Self([0; WORDS]);
    pub(crate) fn intersect(self, other: Self) -> Self {
        Self(std::array::from_fn(|i| self.0[i] & other.0[i]))
    }
    fn union(self, other: Self) -> Self {
        Self(std::array::from_fn(|i| self.0[i] | other.0[i]))
    }
}
impl<const WORDS: usize> Default for Bits<WORDS> {
    fn default() -> Self {
        Self::EMPTY
    }
}
impl<const WORDS: usize> Bits<WORDS> {
    pub(crate) fn insert(&mut self, value: u16) {
        self.0[value as usize / 64] |= 1 << (value as usize % 64);
    }
    pub(crate) fn contains(self, value: u16) -> bool {
        self.0[value as usize / 64] & (1 << (value as usize % 64)) != 0
    }
    pub(crate) fn count(self) -> u32 {
        self.0.iter().map(|word| word.count_ones()).sum()
    }
    pub(crate) fn without(self, other: Self) -> Self {
        Self(std::array::from_fn(|i| self.0[i] & !other.0[i]))
    }
    pub(crate) fn is_empty(self) -> bool {
        self == Self::EMPTY
    }
    fn intersects(self, other: Self) -> bool {
        !self.intersect(other).is_empty()
    }
}
#[derive(Clone, Debug)]
pub enum Tree {
    Leaf(usize),
    Query(u16, Box<Tree>, Box<Tree>),
}
impl Tree {
    pub(crate) fn run(&self, input: u16) -> usize {
        match self {
            Self::Leaf(color) => *color,
            Self::Query(mask, yes, no) => {
                if (input & mask).count_ones() & 1 != 0 {
                    yes.run(input)
                } else {
                    no.run(input)
                }
            }
        }
    }
    pub(crate) fn depth(&self) -> u32 {
        match self {
            Self::Leaf(_) => 0,
            Self::Query(_, yes, no) => 1 + yes.depth().max(no.depth()),
        }
    }
    pub(crate) fn certificate(&self) -> String {
        match self {
            Self::Leaf(color) => format!("[\"leaf\",{color}]"),
            Self::Query(mask, yes, no) => format!(
                "[\"xor\",{mask},{},{}]",
                yes.certificate(),
                no.certificate()
            ),
        }
    }
}
pub struct Instance {
    pub(crate) n: usize,
    pub(crate) inputs: Vec<(u16, usize)>,
    pub(crate) colors: [State; 3],
    pub(crate) cuts: Vec<(u16, State)>,
    pub(crate) separation: Vec<(u16, Differences)>,
    pub(crate) bad: Differences,
    pub(crate) boolean: bool,
}
impl Instance {
    pub(crate) fn new(n: usize) -> Self {
        assert!((1..=MAX_N).contains(&n));
        let mut inputs = Vec::new();
        let mut colors = [State::EMPTY; 3];
        for index in 0..3usize.pow(n as u32) {
            let mut digits = index;
            let mut input = 0u16;
            let mut color = 0;
            for i in 0..n {
                let digit = digits % 3;
                input |= (digit as u16) << (2 * i);
                color += digit;
                digits /= 3;
            }
            inputs.push((input, color % 3));
            colors[color % 3].insert(index as u16);
        }
        let mut bad = Differences::default();
        for &(x, a) in &inputs {
            for &(y, b) in &inputs {
                if a != b {
                    bad.insert(x ^ y);
                }
            }
        }
        let masks = 1u16..(1 << (2 * n));
        let cuts = masks
            .clone()
            .map(|mask| {
                let mut cut = State::EMPTY;
                for (j, &(x, _)) in inputs.iter().enumerate() {
                    if (x & mask).count_ones() & 1 != 0 {
                        cut.insert(j as u16);
                    }
                }
                (mask, cut)
            })
            .collect();
        let separation = masks
            .clone()
            .map(|mask| {
                let mut covered = Differences::default();
                for difference in masks.clone() {
                    if (mask & difference).count_ones() & 1 != 0 {
                        covered.insert(difference);
                    }
                }
                (mask, covered)
            })
            .collect();
        let instance = Self {
            n,
            inputs,
            colors,
            cuts,
            separation,
            bad,
            boolean: false,
        };
        instance.verify_root_reduction();
        instance
    }
    pub(crate) fn all(&self) -> State {
        self.colors.into_iter().fold(State::EMPTY, State::union)
    }
    pub(crate) fn majority(&self, state: State) -> (u32, usize) {
        self.colors
            .iter()
            .enumerate()
            .map(|(color, &mask)| (state.intersect(mask).count(), color))
            .max()
            .unwrap()
    }
    pub(crate) fn root_masks(&self) -> Vec<u16> {
        (1..=self.n)
            .map(|k| (0..k).fold(0, |mask, i| mask | (1 << (2 * i))))
            .collect()
    }
    fn transport(&self, input: u16, mask: u16) -> u16 {
        let active = |i: &usize| (mask >> (2 * i)) & 3 != 0;
        let order = (0..self.n)
            .filter(active)
            .chain((0..self.n).filter(|i| !active(i)));
        order.enumerate().fold(0, |output, (j, i)| {
            let shift = match (mask >> (2 * i)) & 3 {
                2 => 2,
                3 => 1,
                _ => 0,
            };
            let digit = (input >> (2 * i)) & 3;
            let digit = if digit == 3 { 3 } else { (digit + shift) % 3 };
            output | (digit << (2 * j))
        })
    }
    pub(crate) fn verify_root_reduction(&self) {
        // A checked affine bijection preserves every allowed future parity query.
        for &(mask, _) in &self.cuts {
            let k = (0..self.n).filter(|i| (mask >> (2 * i)) & 3 != 0).count();
            let representative = self.root_masks()[k - 1];
            let phase = (0..self.n).filter(|i| (mask >> (2 * i)) & 3 == 3).count() & 1;
            let shift: usize = (0..self.n)
                .map(|i| match (mask >> (2 * i)) & 3 {
                    2 => 2,
                    3 => 1,
                    _ => 0,
                })
                .sum();
            let offset = self.transport(0, mask);
            let basis: Vec<_> = (0..2 * self.n)
                .map(|i| self.transport(1 << i, mask) ^ offset)
                .collect();
            let mut seen = Differences::default();
            for input in 0..(1 << (2 * self.n)) {
                let output = self.transport(input, mask);
                let affine = basis.iter().enumerate().fold(offset, |x, (i, vector)| {
                    if input & (1 << i) != 0 { x ^ vector } else { x }
                });
                assert_eq!(output, affine);
                assert!(!seen.contains(output));
                seen.insert(output);
            }
            for &(input, color) in &self.inputs {
                let output = self.transport(input, mask);
                let output_color: usize = (0..self.n)
                    .map(|i| usize::from((output >> (2 * i)) & 3))
                    .sum();
                assert_eq!(output_color % 3, (color + shift) % 3);
                assert_eq!(
                    (input & mask).count_ones() as usize & 1,
                    ((output & representative).count_ones() as usize & 1) ^ phase
                );
            }
        }
    }
    pub(crate) fn masks(&self, history: Option<[u32; MAX_N]>) -> Vec<u16> {
        let Some(history) = history else {
            return self.cuts.iter().map(|&(mask, _)| mask).collect();
        };
        let mut masks = vec![0];
        for i in 0..self.n {
            let same = (0..i).rev().find(|&j| history[i] == history[j]);
            let old = masks.len();
            for k in 0..old {
                let prefix = masks[k];
                let limit = same.map_or(
                    if history[i] == 0 && !self.boolean {
                        1
                    } else {
                        3
                    },
                    |j| (prefix >> (2 * j)) & 3,
                );
                for local in 1..=limit {
                    masks.push(prefix | (local << (2 * i)));
                }
            }
        }
        masks.swap_remove(0);
        masks.sort_unstable();
        masks
    }
    pub(crate) fn advance(history: Option<[u32; MAX_N]>, mask: u16) -> Option<[u32; MAX_N]> {
        history
            .map(|rows| std::array::from_fn(|i| (rows[i] << 2) | u32::from((mask >> (2 * i)) & 3)))
    }
    pub(crate) fn best(
        &self,
        state: State,
        depth: u32,
        memo: &mut HashMap<(State, u32), u32>,
        history: Option<[u32; MAX_N]>,
    ) -> u32 {
        let mut best = self.majority(state).0;
        let size = state.count();
        if depth == 0 || best == size {
            return best;
        }
        if let Some(&hits) = memo.get(&(state, depth)) {
            return hits;
        }
        if self.boolean && memo.len() >= 2_000_000 {
            eprintln!("INCOMPLETE: classifier exceeded 2000000 exact states; no optimum certified");
            std::process::exit(3);
        }
        let mut seen = HashSet::new();
        for mask in self.masks(history) {
            let yes = state.intersect(self.cuts[usize::from(mask) - 1].1);
            let no = state.without(yes);
            if yes.is_empty() || no.is_empty() || (depth > 1 && !seen.insert(yes.min(no))) {
                continue;
            }
            let next = Self::advance(history, mask);
            let hits = if depth == 1 {
                self.majority(yes).0 + self.majority(no).0
            } else {
                self.best(yes, depth - 1, memo, next) + self.best(no, depth - 1, memo, next)
            };
            best = best.max(hits);
            if best == size {
                break;
            }
        }
        memo.insert((state, depth), best);
        best
    }
    pub(crate) fn witness(
        &self,
        state: State,
        depth: u32,
        memo: &mut HashMap<(State, u32), u32>,
        history: Option<[u32; MAX_N]>,
    ) -> Tree {
        let best = self.best(state, depth, memo, history);
        let (majority, color) = self.majority(state);
        if best == majority {
            return Tree::Leaf(color);
        }
        for mask in self.masks(history) {
            let yes = state.intersect(self.cuts[usize::from(mask) - 1].1);
            let no = state.without(yes);
            let next = Self::advance(history, mask);
            if !yes.is_empty()
                && !no.is_empty()
                && self.best(yes, depth - 1, memo, next) + self.best(no, depth - 1, memo, next)
                    == best
            {
                return Tree::Query(
                    mask,
                    Box::new(self.witness(yes, depth - 1, memo, next)),
                    Box::new(self.witness(no, depth - 1, memo, next)),
                );
            }
        }
        unreachable!("the exact recurrence must have a maximizing query")
    }
    pub(crate) fn fixed(&self) -> Vec<u16> {
        let mut basis = [0u16; 2 * MAX_N];
        let mut rank = 0;
        for difference in 1..(1 << (2 * self.n)) {
            if !self.bad.contains(difference) {
                continue;
            }
            let mut vector = difference;
            for i in (0..2 * self.n).rev() {
                if vector & (1 << i) == 0 {
                    continue;
                }
                if basis[i] != 0 {
                    vector ^= basis[i];
                } else {
                    basis[i] = vector;
                    rank += 1;
                    break;
                }
            }
        }
        // Cardinality certifies that every nonzero vector in the span conflicts.
        assert_eq!(self.bad.count(), (1u32 << rank) - 1);
        let mut remaining = self.bad;
        let mut masks = Vec::new();
        while remaining.count() != 0 {
            let &(mask, covered) = self
                .separation
                .iter()
                .find(|(_, covered)| remaining.intersects(*covered))
                .unwrap();
            masks.push(mask);
            remaining = remaining.without(covered);
        }
        assert_eq!(masks.len(), rank);
        for &(x, a) in &self.inputs {
            for &(y, b) in &self.inputs {
                if a != b {
                    assert!(
                        masks
                            .iter()
                            .any(|mask| ((x ^ y) & mask).count_ones() & 1 != 0)
                    );
                }
            }
        }
        masks
    }
}
pub(crate) fn solve(n: usize, reduced: bool) -> (Vec<u32>, Vec<u16>, Vec<String>) {
    let instance = Instance::new(n);
    let all = instance.all();
    let history = reduced.then_some([0; MAX_N]);
    let mut memo = HashMap::new();
    let mut hits = Vec::new();
    let mut certificates = Vec::new();
    for depth in 0..=2 * n as u32 {
        let correct = instance.best(all, depth, &mut memo, history);
        assert!(3 * correct <= all.count() + ((1 << depth) - 1) * (2 << n));
        let tree = instance.witness(all, depth, &mut memo, history);
        assert!(tree.depth() <= depth);
        assert_eq!(
            instance
                .inputs
                .iter()
                .filter(|&&(x, color)| tree.run(x) == color)
                .count(),
            correct as usize
        );
        hits.push(correct);
        certificates.push(tree.certificate());
        if correct == all.count() {
            break;
        }
    }
    assert_eq!(hits.last(), Some(&all.count()));
    (hits, instance.fixed(), certificates)
}
pub(crate) fn search(n: usize) -> (Vec<u32>, Vec<u16>, Vec<String>) {
    solve(n, true)
}
pub(crate) fn main() {
    let args: Vec<_> = std::env::args().skip(1).collect();
    let selected = match args.as_slice() {
        [] => (1..=4).collect::<Vec<_>>(),
        [flag] if flag == "--help" => {
            println!("usage: mod3_search [--n 1..={MAX_N}]");
            return;
        }
        [flag, value] if flag == "--n" => match value.parse::<usize>() {
            Ok(n) if (1..=MAX_N).contains(&n) => vec![n],
            _ => {
                eprintln!("--n must be in 1..={MAX_N}");
                std::process::exit(2);
            }
        },
        _ => {
            eprintln!("usage: mod3_search [--n 1..={MAX_N}]");
            std::process::exit(2);
        }
    };
    for n in selected {
        let (hits, masks, certificates) = search(n);
        println!(
            "n={n} optimal_hits_by_depth={hits:?} adaptive={} fixed={}",
            hits.len() - 1,
            masks.len()
        );
        println!("n={n} fixed_masks={masks:?}");
        for (depth, certificate) in certificates.iter().enumerate() {
            println!(
                "n={n} depth={depth} hits={} certificate={certificate}",
                hits[depth]
            );
        }
    }
}
