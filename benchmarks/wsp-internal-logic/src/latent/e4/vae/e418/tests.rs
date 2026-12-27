use std::collections::HashSet;

use super::super::data::{
    CONDITIONS, FOLDS, MODES, SEEDS, code_of_logits, condition, target, train_conditions,
};
use super::super::e412::{Features, Task, feature_dim, feature_vec, target_for};
use super::super::e414::{design, matrix_rank};
use super::super::e416::train_for;
use super::super::e417::random_partitions;
use super::{
    FeatureSet, TASKS, TERM_COUNT, model_seed, random_pair_counts, select_pair, task_oracle_terms,
    term_tag,
};

#[test]
fn multi_cubic_targets_are_mode_bijections_with_expected_bits() {
    for task in TASKS {
        for ci in 0..CONDITIONS {
            let c = condition(ci);
            let mut codes = HashSet::new();
            for mode in 0..MODES {
                let y = target_for(task, ci, mode);
                let flip = if mode & 4 == 0 { 1.0 } else { -1.0 };
                let base = target(ci, mode);
                assert_eq!(y[0], flip * c[0] * c[1] * c[2]);
                if task == Task::MultiCubicA {
                    assert_eq!(y[1], flip * c[0] * c[1] * c[3]);
                    assert_eq!(y[3], flip * c[1]);
                } else {
                    assert_eq!(y[1], flip * c[0] * c[2] * c[3]);
                    assert_eq!(y[3], flip * c[2]);
                }
                assert_eq!(y[2], flip * c[0]);
                assert_eq!(y[4..], base[4..]);
                codes.insert(code_of_logits(&y));
            }
            assert_eq!(codes.len(), MODES, "task={task:?} ci={ci}");
        }
        for mode in 0..MODES {
            let codes: HashSet<usize> = (0..CONDITIONS)
                .map(|ci| code_of_logits(&target_for(task, ci, mode)))
                .collect();
            assert_eq!(codes.len(), CONDITIONS, "task={task:?} mode={mode}");
        }
    }
}

#[test]
fn term_dictionary_and_term_pair_features_match_monomials() {
    let tags: Vec<&str> = (0..TERM_COUNT).map(term_tag).collect();
    assert_eq!(
        tags,
        [
            "p01", "p02", "p03", "p12", "p13", "p23", "tri012", "tri013", "tri023", "tri123",
        ]
    );
    let c = condition(5);
    let two_triples = feature_vec(&c, Features::TermPair(6, 8));
    assert_eq!(feature_dim(Features::TermPair(6, 8)), 6);
    assert_eq!(two_triples.len(), 6);
    assert_eq!(&two_triples[..4], &c[..]);
    assert_eq!(two_triples[4], c[0] * c[1] * c[2]);
    assert_eq!(two_triples[5], c[0] * c[2] * c[3]);
    let pair_triple = feature_vec(&c, Features::TermPair(0, 9));
    assert_eq!(pair_triple[4], c[0] * c[1]);
    assert_eq!(pair_triple[5], c[1] * c[2] * c[3]);
}

#[test]
fn fold_selection_recovers_both_cubic_terms_with_rank_seven() {
    for task in TASKS {
        let oracle = task_oracle_terms(task);
        assert_eq!(
            oracle,
            if task == Task::MultiCubicA {
                [6, 7]
            } else {
                [6, 8]
            }
        );
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let sel = select_pair(task, &train);
            assert_eq!(sel.oracle_terms, oracle);
            assert_eq!(sel.terms, oracle, "task={task:?} fold={fold}");
            for out in sel.outputs {
                assert!(out.sse < 1e-18, "task={task:?} fold={fold}");
                assert!(out.runner_sse > 1.0, "task={task:?} fold={fold}");
                assert_eq!(out.rank, 6);
            }
            assert_eq!(sel.pair_rank, 7);
            assert_eq!(sel.oracle_rank, 7);
            assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5);
            assert_eq!(matrix_rank(&design(Features::AllTriple, &train)), 7);
            assert_eq!(feature_dim(Features::AllTriple) + 1, 9);
            assert_eq!(
                FeatureSet::SelectedPair.features(task, fold),
                Features::TermPair(oracle[0], oracle[1])
            );
            assert_eq!(
                FeatureSet::OraclePair.features(task, fold),
                Features::TermPair(oracle[0], oracle[1])
            );
            assert_eq!(
                FeatureSet::OracleOne.features(task, fold),
                Features::TripleTerm(0)
            );
            assert_eq!(FeatureSet::Raw.features(task, fold), Features::Raw);
            assert_eq!(
                FeatureSet::AllTriple.features(task, fold),
                Features::AllTriple
            );
        }
    }
}

#[test]
fn random_pair_audit_counts_and_alias_cases() {
    assert_eq!(
        random_pair_counts(Task::MultiCubicA),
        [127, 127, 128, 128, 128, 128]
    );
    assert_eq!(
        random_pair_counts(Task::MultiCubicB),
        [126, 127, 127, 128, 128, 128]
    );
    let parts = random_partitions();
    let cases = [
        (Task::MultiCubicA, 15usize, 1usize, ["p02", "tri013"]),
        (Task::MultiCubicB, 8usize, 0usize, ["tri012", "p02"]),
        (Task::MultiCubicB, 15usize, 1usize, ["p02", "tri023"]),
    ];
    for (task, pi, fi, expected) in cases {
        let held = &parts[pi][fi];
        let train = train_for(held);
        let sel = select_pair(task, &train);
        let selected = [term_tag(sel.terms[0]), term_tag(sel.terms[1])];
        assert_eq!(selected, expected, "task={task:?} part={pi} fold={fi}");
        assert_ne!(sel.terms, sel.oracle_terms);
        assert_eq!(sel.pair_rank, 7);
        assert_eq!(sel.oracle_rank, 7);
        for (oi, out) in sel.outputs.into_iter().enumerate() {
            assert!(out.sse < 1e-18);
            if sel.terms[oi] == sel.oracle_terms[oi] {
                assert!(out.runner_sse > 1.0);
            } else {
                assert!(out.runner_sse < 1e-18);
            }
            assert_eq!(out.rank, 6);
        }
    }
}

#[test]
fn model_seed_family_is_unique_and_task_isolated() {
    let mut seen = HashSet::new();
    for task in TASKS {
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let ms = model_seed(task, fold, seed);
                assert_ne!(ms, 0);
                assert!(seen.insert(ms));
            }
        }
    }
    assert_eq!(seen.len(), TASKS.len() * FOLDS.len() * SEEDS);
    assert_eq!(
        model_seed(Task::MultiCubicA, 1, 2),
        model_seed(Task::MultiCubicA, 1, 2)
    );
    assert_ne!(
        model_seed(Task::MultiCubicA, 0, 0),
        model_seed(Task::MultiCubicB, 0, 0)
    );
}
