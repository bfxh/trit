use std::collections::HashSet;

use super::super::data::{CONDITIONS, SEEDS};
use super::super::e412::Task;
use super::super::e416::train_for;
use super::super::e417::random_partitions;
use super::super::e419::TASKS;
use super::{FeatureChoice, PARTITIONS, fold_selection, model_seed};

fn alias_folds(parts: &[[[usize; 4]; 4]], task: Task, joint: bool) -> Vec<(usize, usize)> {
    let mut out = Vec::new();
    for &part in &PARTITIONS {
        for fold in 0..4 {
            let sel = fold_selection(task, &parts[part][fold]);
            let mismatch = if joint {
                !sel.joint_match
            } else {
                !sel.ind_match
            };
            if mismatch {
                out.push((part, fold));
            }
        }
    }
    out
}

#[test]
fn chosen_partitions_cover_all_e419_independent_alias_folds() {
    let parts = random_partitions();
    assert_eq!(
        alias_folds(&parts, Task::MultiNonlinA, false),
        vec![(8, 0), (15, 1), (18, 0)]
    );
    assert_eq!(
        alias_folds(&parts, Task::MultiNonlinB, false),
        vec![(8, 0), (8, 1)]
    );
    let joint_a = alias_folds(&parts, Task::MultiNonlinA, true);
    assert_eq!(joint_a.len(), 14);
    assert_eq!(joint_a.iter().filter(|&&(p, _)| p == 8).count(), 3);
    assert_eq!(alias_folds(&parts, Task::MultiNonlinB, true), vec![(8, 0), (8, 1)]);
}

#[test]
fn alias_fold_terms_and_ranks_match_e419_audit() {
    let parts = random_partitions();

    let a8 = fold_selection(Task::MultiNonlinA, &parts[8][0]);
    assert_eq!(a8.ind, [0, 3, 6, 1]);
    assert_eq!(a8.ind_rank, 9);
    assert_eq!(a8.joint, [0, 1, 3, 6]);
    assert_eq!(a8.near_count, 2);

    let a15 = fold_selection(Task::MultiNonlinA, &parts[15][1]);
    assert_eq!(a15.ind, [0, 0, 1, 8]);
    assert_eq!(a15.ind_rank, 8);
    assert_eq!(a15.oracle_rank, 8);

    let a18 = fold_selection(Task::MultiNonlinA, &parts[18][0]);
    assert_eq!(a18.ind, [0, 0, 6, 8]);
    assert_eq!(a18.ind_rank, 8);

    let b8 = fold_selection(Task::MultiNonlinB, &parts[8][0]);
    assert_eq!(b8.ind, [1, 4, 7, 1]);
    assert_eq!(b8.ind_rank, 8);
    assert_eq!(b8.joint, [0, 1, 4, 7]);

    let b8f1 = fold_selection(Task::MultiNonlinB, &parts[8][1]);
    assert_eq!(b8f1.ind, [0, 4, 7, 8]);
    assert_eq!(b8f1.ind_rank, 9);
    assert_eq!(b8f1.oracle_rank, 8);
}

#[test]
fn feature_choice_tracks_selection_identity() {
    let parts = random_partitions();
    for task in TASKS {
        for &part in &PARTITIONS {
            for fold in 0..4 {
                let held = parts[part][fold];
                let train = train_for(&held);
                let sel = fold_selection(task, &held);
                let oracle = FeatureChoice::OracleFour.features(task, &train);
                let ind = FeatureChoice::SelectedInd4.features(task, &train);
                let joint = FeatureChoice::SelectedJoint4.features(task, &train);
                assert_eq!(ind == oracle, sel.ind_match, "ind task={task:?} p{part}f{fold}");
                assert_eq!(joint == oracle, sel.joint_match, "joint task={task:?} p{part}f{fold}");
            }
        }
    }
}

#[test]
fn model_seeds_are_unique_across_tasks_partitions_folds_and_seeds() {
    let mut seen = HashSet::new();
    for task in TASKS {
        for &part in &PARTITIONS {
            for fold in 0..4 {
                for seed in 0..SEEDS {
                    let key = model_seed(task, part, fold, seed);
                    assert!(seen.insert(key), "duplicate seed {key:#x}");
                }
            }
        }
    }
    assert_eq!(seen.len(), TASKS.len() * PARTITIONS.len() * 4 * SEEDS);
}

#[test]
fn chosen_partitions_are_balanced_and_disjoint() {
    let parts = random_partitions();
    for &part in &PARTITIONS {
        let mut all: Vec<usize> = parts[part].iter().flatten().copied().collect();
        assert_eq!(all.len(), CONDITIONS);
        all.sort_unstable();
        assert_eq!(all, (0..CONDITIONS).collect::<Vec<_>>());
    }
}
