#![forbid(unsafe_code)]

#[path = "mod3_parity.rs"]
pub(crate) mod mod3_parity;
#[path = "mod3_classifier_roots.rs"]
pub(crate) mod roots;
use mod3_parity::mod3_search::{Instance, MAX_N, State, Tree};
use std::collections::{HashMap, HashSet};

fn feasible(
    instance: &Instance,
    state: State,
    depth: u32,
    history: Option<[u32; MAX_N]>,
    memo: &mut HashMap<(State, u32), Option<Tree>>,
) -> Option<Tree> {
    let (count, color) = instance.majority(state);
    if count == state.count() {
        return Some(Tree::Leaf(color));
    }
    if depth == 0 {
        return None;
    }
    if depth == 1 {
        return roots::separable(instance, state);
    }
    if memo.contains_key(&(state, depth)) {
        return memo[&(state, depth)].clone();
    }
    if memo.len() >= 2_000_000 {
        eprintln!("INCOMPLETE: classifier decision search exceeded 2000000 states");
        std::process::exit(3);
    }
    let mut seen = HashSet::new();
    for mask in instance.masks(history) {
        let yes = state.intersect(instance.cuts[usize::from(mask) - 1].1);
        let no = state.without(yes);
        if yes.is_empty() || no.is_empty() || !seen.insert(yes.min(no)) {
            continue;
        }
        let next = Instance::advance(history, mask);
        if let Some(l) = feasible(instance, yes, depth - 1, next, memo)
            && let Some(r) = feasible(instance, no, depth - 1, next, memo)
        {
            let tree = Tree::Query(mask, Box::new(l), Box::new(r));
            memo.insert((state, depth), Some(tree.clone()));
            return Some(tree);
        }
    }
    memo.insert((state, depth), None);
    None
}

pub(crate) fn optimal_classifier(n: usize, residue: usize) -> (usize, Tree) {
    let mut instance = Instance::new(n);
    let all = instance.all();
    let yes = instance.colors[residue];
    instance.colors = [all.without(yes), yes, State::EMPTY];
    instance.boolean = true;
    let candidate = if n == 5 {
        roots::feasible_root(&instance, all, n as u32 - 1, residue, &mut HashMap::new())
    } else {
        feasible(
            &instance,
            all,
            n as u32,
            Some([0; MAX_N]),
            &mut HashMap::new(),
        )
    };
    let result = candidate.unwrap_or_else(|| roots::protocol(n, 0, 0, 0, false, residue));
    for &(input, color) in &instance.inputs {
        assert_eq!(result.run(input), usize::from(color == residue));
    }
    assert!((n..=n + 1).contains(&(result.depth() as usize)));
    (result.depth() as usize, result)
}

pub(crate) fn main() {
    let args: Vec<_> = std::env::args().skip(1).collect();
    if args.is_empty() {
        mod3_parity::main();
        return;
    }
    if args.as_slice() == ["--help"] {
        println!("usage: mod3_classifier 1..=5 0..=2");
        return;
    }
    if let [size, residue] = args.as_slice() {
        let Some(n) = size
            .parse::<usize>()
            .ok()
            .filter(|n| (1..=MAX_N).contains(n))
        else {
            std::process::exit(2);
        };
        let Some(residue) = residue.parse::<usize>().ok().filter(|r| *r < 3) else {
            std::process::exit(2);
        };
        let (depth, tree) = optimal_classifier(n, residue);
        println!(
            "n={n} residue={residue} exact_classifier_depth={depth} certificate={}",
            tree.certificate()
        );
    } else {
        std::process::exit(2);
    }
}
