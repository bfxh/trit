use std::collections::HashSet;

use super::super::data::{
    CONDITIONS, FOLDS, MODES, SEEDS, code_of_logits, condition, target, train_conditions,
};
use super::super::e412::spec::feature_tag;
use super::super::e412::{Features, Task, feature_dim, feature_vec, target_for};
use super::super::e414::{design, matrix_rank};
use super::{
    FeatureSet, OUTPUT_COUNT, RandomIndep, RandomJoint, TASKS, TERM_COUNT, four_features,
    joint_near, joint_sse, model_seed, nested_output, random_indep_counts, random_joint_counts,
    select_four, task_oracle_terms, term_tag,
};

fn expected_terms(task: Task) -> [usize; OUTPUT_COUNT] {
    if task == Task::MultiNonlinA {
        [0, 3, 6, 8]
    } else {
        [1, 4, 7, 8]
    }
}

#[test]
fn multi_nonlin_targets_are_mode_bijections_with_expected_terms() {
    for task in TASKS {
        assert_eq!(task_oracle_terms(task), expected_terms(task));
        let tags: Vec<&str> = task_oracle_terms(task).iter().map(|&t| term_tag(t)).collect();
        assert_eq!(
            tags,
            if task == Task::MultiNonlinA {
                vec!["p01", "p12", "tri012", "tri023"]
            } else {
                vec!["p02", "p13", "tri013", "tri023"]
            }
        );
        for ci in 0..CONDITIONS {
            let c = condition(ci);
            let mut codes = HashSet::new();
            for mode in 0..MODES {
                let y = target_for(task, ci, mode);
                let flip = if mode & 4 == 0 { 1.0 } else { -1.0 };
                let base = target(ci, mode);
                let expected = if task == Task::MultiNonlinA {
                    [
                        flip * c[0] * c[1],
                        flip * c[1] * c[2],
                        flip * c[0] * c[1] * c[2],
                        flip * c[0] * c[2] * c[3],
                    ]
                } else {
                    [
                        flip * c[0] * c[2],
                        flip * c[1] * c[3],
                        flip * c[0] * c[1] * c[3],
                        flip * c[0] * c[2] * c[3],
                    ]
                };
                assert_eq!(&y[..4], &expected);
                assert_eq!(&y[4..], &base[4..]);
                codes.insert(code_of_logits(&y));
            }
            assert_eq!(codes.len(), MODES);
        }
        for mode in 0..MODES {
            let codes: HashSet<usize> = (0..CONDITIONS)
                .map(|ci| code_of_logits(&target_for(task, ci, mode)))
                .collect();
            assert_eq!(codes.len(), CONDITIONS);
        }
    }
}

#[test]
fn term_four_features_match_monomials_and_dims() {
    assert_eq!(TERM_COUNT, 10);
    let tags: Vec<&str> = (0..TERM_COUNT).map(term_tag).collect();
    assert_eq!(
        tags,
        [
            "p01", "p02", "p03", "p12", "p13", "p23", "tri012", "tri013", "tri023", "tri123",
        ]
    );
    let c = condition(6);
    let features = Features::TermFour(0, 5, 7, 9);
    assert_eq!(feature_tag(features), "four");
    assert_eq!(feature_dim(features), 8);
    let x = feature_vec(&c, features);
    assert_eq!(x.len(), 8);
    assert_eq!(&x[..4], &c[..]);
    assert_eq!(x[4], c[0] * c[1]);
    assert_eq!(x[5], c[2] * c[3]);
    assert_eq!(x[6], c[0] * c[1] * c[3]);
    assert_eq!(x[7], c[1] * c[2] * c[3]);
}

#[test]
fn fixed_fold_selection_recovers_four_terms_and_exposes_joint_alias() {
    for task in TASKS {
        let oracle = task_oracle_terms(task);
        let alias = if task == Task::MultiNonlinA {
            [0, 3, 6, 7]
        } else {
            [1, 4, 6, 7]
        };
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let sel = select_four(task, &train);
            assert_eq!(sel.oracle_terms, oracle);
            assert_eq!(sel.terms, oracle);
            for out in sel.outputs {
                assert!(out.sse < 1e-18);
                assert!(out.runner_sse > 1.0);
                assert_eq!(out.rank, 6);
            }
            assert_eq!(sel.four_rank, 9);
            assert_eq!(sel.oracle_rank, 9);
            assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5);
            assert_eq!(matrix_rank(&design(Features::AllTriple, &train)), 7);
            assert_eq!(
                FeatureSet::SelectedInd4.features(task, fold),
                four_features(oracle)
            );
            assert_eq!(
                FeatureSet::OracleFour.features(task, fold),
                four_features(oracle)
            );
            assert_eq!(
                FeatureSet::OracleOne.features(task, fold),
                super::single_term_features(oracle[0])
            );

            let (joint, near) = joint_near(task, &train);
            assert_eq!(joint.terms, alias);
            assert_eq!(joint.rank, 9);
            assert_eq!(joint.near_count, 3);
            assert_eq!(near.len(), 3);
            assert!(near.iter().any(|&(terms, _)| terms == oracle));
            assert!(joint.sse < 1e-18);
            assert_eq!(
                FeatureSet::SelectedJoint4.features(task, fold),
                four_features(alias)
            );
            let all: Vec<usize> = (0..CONDITIONS).collect();
            assert!(joint_sse(task, alias, &all) > 100.0);
            assert!(joint_sse(task, oracle, &all) < 1e-18);

            for o in 0..OUTPUT_COUNT {
                let nested = nested_output(task, o, &train);
                assert_eq!(nested.chosen, oracle[o]);
                assert_eq!(nested.votes[oracle[o]], 12);
                assert!(!nested.split);
                assert!(nested.sum_sse < 1e-18);
            }
        }
    }
}

#[test]
fn random_indep_nested_and_joint_counts() {
    let a: RandomIndep = random_indep_counts(Task::MultiNonlinA);
    assert_eq!(a.all4, 125);
    assert_eq!(a.per_out, [128, 126, 127, 127]);
    assert_eq!(a.four_rank9, 125);
    assert_eq!(a.oracle_rank9, 125);
    assert_eq!(a.raw_rank5, 128);
    assert_eq!(a.nested_all4, 125);
    assert_eq!(a.nested_eq_outer, 128);
    assert_eq!(a.nested_per_out, [128, 126, 127, 127]);
    assert_eq!(a.nested_split_calls, 138);
    let b: RandomIndep = random_indep_counts(Task::MultiNonlinB);
    assert_eq!(b.all4, 126);
    assert_eq!(b.per_out, [127, 128, 128, 127]);
    assert_eq!(b.four_rank9, 126);
    assert_eq!(b.oracle_rank9, 125);
    assert_eq!(b.raw_rank5, 128);
    assert_eq!(b.nested_all4, 126);
    assert_eq!(b.nested_eq_outer, 128);
    assert_eq!(b.nested_per_out, [127, 128, 128, 127]);
    assert_eq!(b.nested_split_calls, 177);

    let ja: RandomJoint = random_joint_counts(Task::MultiNonlinA);
    assert_eq!((ja.all4, ja.tie_folds, ja.near_total, ja.max_near), (64, 65, 382, 24));
    let jb: RandomJoint = random_joint_counts(Task::MultiNonlinB);
    assert_eq!((jb.all4, jb.tie_folds, jb.near_total, jb.max_near), (123, 7, 180, 22));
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
        model_seed(Task::MultiNonlinA, 1, 2),
        model_seed(Task::MultiNonlinA, 1, 2)
    );
    assert_ne!(
        model_seed(Task::MultiNonlinA, 0, 0),
        model_seed(Task::MultiNonlinB, 0, 0)
    );
}
