#![forbid(unsafe_code)]
#[path = "mod3_classifier.rs"]
mod mod3_classifier;
#[path = "mod3_curve.rs"]
mod mod3_curve;
#[path = "mod3_rounds.rs"]
mod mod3_rounds;
use mod3_classifier::{mod3_parity, optimal_classifier};
use mod3_curve::classify;
use mod3_parity::mod3_search;
use mod3_parity::{SYMBOL, carry_word, check, random_word};
use mod3_rounds::rounds_search;
use mod3_search::{Instance, MAX_N};
#[cfg(test)]
use mod3_search::{search, solve};
use std::collections::HashMap;
use trit_core::{Ternary, TriVec};
fn randomized(n: usize) -> (u32, u32) {
    let instance = Instance::new(n);
    let all = instance.all();
    let mut memo = HashMap::new();
    for depth in 0..=n as u32 + 1 {
        let correct = instance.best(all, depth, &mut memo, Some([0; MAX_N]));
        if 3 * correct < 2 * all.count() {
            continue;
        }
        let tree = instance.witness(all, depth, &mut memo, Some([0; MAX_N]));
        for &(input, color) in &instance.inputs {
            let mut hits = 0;
            for &(seed, offset) in &instance.inputs {
                let shifted = (0..n).fold(0u16, |out, i| {
                    let digit = (((input >> (2 * i)) & 3) + ((seed >> (2 * i)) & 3)) % 3;
                    out | (digit << (2 * i))
                });
                hits += u32::from(tree.run(shifted) == (color + offset) % 3);
            }
            assert_eq!(hits, correct);
        }
        return (depth, correct);
    }
    unreachable!("an exact tree is also a randomized upper bound")
}
fn proof_vectors() {
    println!("import TritFormal.TritSketch\nopen TritFormal.TritParity");
    let mut seed = 0x8269_43fa_51c2_d07b;
    let mut count = 0;
    for n in [0, 1, 2, 31, 32, 63, 64, 65, 127, 128, 129, 257] {
        let mut samples = vec![random_word(n, &mut seed)];
        samples.extend(SYMBOL.map(|symbol| vec![symbol; n]));
        for word in samples {
            check(&word);
            let packed = TriVec::from_ternary(&word);
            let mut a_scalar = vec![0u64; n.div_ceil(64)];
            let mut b_scalar = a_scalar.clone();
            for (i, symbol) in word.iter().enumerate() {
                a_scalar[i / 64] |= u64::from(*symbol == Ternary::True) << (i % 64);
                b_scalar[i / 64] |= u64::from(*symbol == Ternary::Unknown) << (i % 64);
            }
            assert_eq!(packed.ones(), a_scalar);
            let stored_b = packed
                .unknowns()
                .map_or_else(|| vec![0; b_scalar.len()], <[u64]>::to_vec);
            assert_eq!(stored_b, b_scalar);
            for (i, &a) in packed.ones().iter().enumerate() {
                let b = packed.unknowns().map_or(0, |bits| bits[i]);
                let (q, carry) = carry_word(a, b);
                println!("example : Carry.rustWord {a}#64 {b}#64 = ({q}#64, {carry}) := by decide");
                count += 1;
            }
        }
    }
    eprintln!("verified Rust packing, tail and carry; Lean word obligations={count}");
}
fn main() {
    let args: Vec<_> = std::env::args().skip(1).collect();
    if args.as_slice() == ["--proof-vectors"] {
        proof_vectors();
        return;
    }
    if args.is_empty() {
        mod3_classifier::main();
        return;
    }
    if args.first().is_some_and(|arg| arg == "--n") {
        mod3_search::main();
        return;
    }
    let valid_n = |s: &str| s.parse::<usize>().ok().filter(|n| (1..=MAX_N).contains(n));
    match args.as_slice() {
        [flag, size, residue] if flag == "--classify-depth" => {
            let Some(n) = valid_n(size) else {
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
        }
        [flag, size, residue] if flag == "--classify" => {
            let Some(n) = valid_n(size) else {
                std::process::exit(2);
            };
            let Some(residue) = residue.parse::<usize>().ok().filter(|r| *r < 3) else {
                std::process::exit(2);
            };
            let (hits, certificates) = classify(n, residue);
            println!(
                "n={n} residue={residue} classifier_hits={hits:?} depth={}",
                hits.len() - 1
            );
            for (depth, certificate) in certificates.iter().enumerate() {
                println!(
                    "n={n} residue={residue} depth={depth} hits={} certificate={certificate}",
                    hits[depth]
                );
            }
        }
        [flag, size] if flag == "--randomized" => {
            let Some(n) = valid_n(size) else {
                std::process::exit(2);
            };
            let (depth, hits) = randomized(n);
            println!(
                "n={n} randomized_optimal_depth={depth} successes_per_input={hits} uniform_seeds={}",
                3usize.pow(n as u32)
            );
        }
        [flag, size] if flag == "--rounds" => {
            let Some(n) = valid_n(size).filter(|n| *n <= 4) else {
                std::process::exit(2);
            };
            let (cost, first, second) = rounds_search(n);
            println!("n={n} rounds=2 optimal_cost={cost} first_masks={first:?}");
            for (answers, masks) in second {
                println!("n={n} answers={answers} second_masks={masks:?}");
            }
        }
        [] => println!(
            "usage: mod3_research --classify 1..=5 0..=2 | --classify-depth 1..=5 0..=2 | --randomized 1..=5 | --rounds 1..=4 | --n 1..=5 | --proof-vectors"
        ),
        [flag] if flag == "--help" => println!(
            "usage: mod3_research --classify 1..=5 0..=2 | --classify-depth 1..=5 0..=2 | --randomized 1..=5 | --rounds 1..=4 | --n 1..=5 | --proof-vectors"
        ),
        _ => std::process::exit(2),
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn independently_optimal() {
        for n in 1..=3 {
            let (hits, masks, _) = search(n);
            assert_eq!((hits.len() - 1, masks.len()), (n + 1, 2 * n));
            assert_eq!(hits[0], 3u32.pow(n as u32 - 1));
            assert!(hits.windows(2).all(|p| p[0] <= p[1]));
        }
    }
    #[test]
    fn four_trits_are_independently_optimal() {
        let (hits, masks, _) = search(4);
        assert_eq!((hits.len() - 1, masks.len()), (5, 8));
        assert_eq!(hits[0], 27);
        assert_eq!(hits.last(), Some(&81));
    }
    #[test]
    fn legacy_curves_match_unreduced_search() {
        for (n, expected) in [
            (1, vec![1, 2, 3]),
            (2, vec![3, 5, 8, 9]),
            (3, vec![9, 13, 19, 24, 27]),
        ] {
            assert_eq!(solve(n, false).0, expected);
            assert_eq!(search(n).0, expected);
        }
    }
    #[test]
    fn four_trits_have_full_exact_certificates() {
        let (hits, masks, certificates) = search(4);
        assert_eq!(hits, vec![27, 35, 47, 61, 75, 81]);
        assert_eq!(hits.len() - 1, 5);
        assert_eq!(hits[0], 27);
        assert_eq!(hits.last(), Some(&81));
        assert_eq!(masks.len(), 8);
        assert_eq!(certificates.len(), hits.len());
        assert!(hits.windows(2).all(|pair| pair[0] <= pair[1]));
    }
    #[test]
    fn history_reduction_matches_unreduced_four_trit_search() {
        assert_eq!(solve(4, false).0, search(4).0);
    }
    #[test]
    fn five_trits_have_full_exact_certificates() {
        let (hits, masks, certificates) = search(5);
        assert_eq!(hits, vec![81, 97, 121, 149, 187, 226, 243]);
        assert_eq!(masks.len(), 10);
        assert_eq!(certificates.len(), 7);
    }
    #[test]
    fn classifier_decision_matches_small_exact_curves() {
        for n in 1..=4 {
            assert_eq!(optimal_classifier(n, 0).0, classify(n, 0).0.len() - 1);
        }
    }
    #[test]
    fn five_trit_classifier_curve_is_exact() {
        let (hits, certificates) = classify(5, 0);
        assert_eq!(hits, vec![162, 162, 174, 192, 219, 239, 243]);
        assert_eq!(certificates.len(), hits.len());
    }
    #[test]
    fn classifier_depths_match_independent_small_search() {
        for n in 1..=3 {
            for residue in 0..3 {
                let (hits, _) = classify(n, residue);
                assert_eq!(hits.len() - 1, n);
                assert_eq!(hits.last(), Some(&3u32.pow(n as u32)));
            }
        }
    }
    #[test]
    fn randomized_depths_have_uniform_per_input_success() {
        for (n, depth) in [(1, 1), (2, 2), (3, 2), (4, 3)] {
            let (actual, hits) = randomized(n);
            assert_eq!(actual, depth);
            assert!(3 * hits >= 2 * 3u32.pow(n as u32));
        }
    }
    #[test]
    fn two_round_pair_saves_one_query() {
        assert_eq!(rounds_search(2).0, 3);
    }
    #[test]
    fn four_trits_two_rounds_cost_six() {
        let (cost, first, certificates) = rounds_search(4);
        assert_eq!(cost, 6);
        assert_eq!(first, vec![5, 80]);
        assert_eq!(certificates.len(), 4);
        assert!(
            certificates
                .iter()
                .all(|(_, masks)| masks.len() <= cost - first.len())
        );
    }
    #[test]
    fn every_root_query_has_a_checked_affine_transport() {
        for n in 1..=MAX_N {
            Instance::new(n).verify_root_reduction();
        }
    }
    #[test]
    fn unsupported_sizes_are_rejected() {
        for n in [0, MAX_N + 1, usize::MAX] {
            assert!(std::panic::catch_unwind(|| Instance::new(n)).is_err());
        }
    }
    #[test]
    fn conflicting_difference_span_is_complete() {
        for n in 1..=MAX_N {
            let instance = Instance::new(n);
            assert_eq!(instance.bad.count(), (1 << (2 * n)) - 1);
            assert_eq!(instance.fixed().len(), 2 * n);
        }
    }
}
