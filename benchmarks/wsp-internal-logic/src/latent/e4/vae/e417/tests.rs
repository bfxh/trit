use std::collections::HashSet;

use super::super::data::{CONDITIONS, FOLDS, SEEDS};
use super::super::e412::spec::task_tag;
use super::super::e412::{Features, Task};
use super::super::e414::{design, matrix_rank};
use super::super::e415::{
    DICT_LEN, TASKS, candidate_scores, dict_features, dict_tag, select_candidates,
    task_oracle_features, task_term,
};
use super::super::e416::{PARTITIONS as E416_PARTITIONS, part_seed, train_for};
use super::{MODEL_PARTITIONS, RANDOM_PARTITIONS, audit_counts, model_seed, random_partitions};

#[test]
fn random_partitions_are_deterministic_unique_and_balanced() {
    let parts = random_partitions();
    assert_eq!(parts.len(), RANDOM_PARTITIONS);
    assert_eq!(parts.len(), 32);
    assert_eq!(
        parts[0],
        [[0, 1, 9, 14], [2, 5, 6, 10], [3, 4, 8, 11], [7, 12, 13, 15],]
    );
    let mut seen = HashSet::new();
    for part in &parts {
        let mut flat: Vec<usize> = part.iter().flatten().copied().collect();
        flat.sort_unstable();
        assert_eq!(flat, (0..CONDITIONS).collect::<Vec<_>>());
        assert!(part.iter().all(|g| g.windows(2).all(|w| w[0] < w[1])));
        assert!(seen.insert(*part));
    }
    assert_eq!(seen.len(), RANDOM_PARTITIONS);
    assert_eq!(random_partitions(), parts);
    assert_eq!(MODEL_PARTITIONS, [0, 1, 2, 3]);
}

#[test]
fn random_partition_audit_matches_precomputed_counts() {
    let expected: [[usize; 8]; 4] = [
        [127, 127, 128, 47, 112, 1460, 128, 128],
        [128, 128, 128, 50, 88, 1470, 128, 128],
        [127, 127, 128, 56, 100, 1450, 128, 128],
        [127, 127, 128, 57, 96, 1440, 128, 128],
    ];
    for (ti, task) in TASKS.iter().enumerate() {
        assert_eq!(
            audit_counts(*task),
            expected[ti],
            "task={}",
            task_tag(*task)
        );
    }
}

#[test]
fn rare_random_alias_folds_pick_quadratic_standins_with_rank_six() {
    let parts = random_partitions();
    let cases = [
        (Task::Cubic, 15usize, 1usize, "p02"),
        (Task::Cubic023, 8usize, 0usize, "p02"),
        (Task::Cubic123, 16usize, 2usize, "p13"),
    ];
    for (task, pi, fi, expected) in cases {
        let held = &parts[pi][fi];
        let train = train_for(held);
        let sel = select_candidates(task, &train);
        let oracle = task_oracle_features(task);
        assert_eq!(
            dict_tag(sel.chosen),
            expected,
            "task={task:?} part={pi} fold={fi}"
        );
        assert_ne!(sel.chosen, 7 + task_term(task));
        assert_eq!(matrix_rank(&design(dict_features(sel.chosen), &train)), 6);
        assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5);
        assert_eq!(matrix_rank(&design(oracle, &train)), 6);
        let scores = candidate_scores(task, &train);
        let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
        assert!(scores[sel.chosen] <= min + 1e-18);
        assert!(scores[7 + task_term(task)] <= min + 1e-18);
    }
}

#[test]
fn p3_mixed_split_inner_folds_have_expected_near_tie_counts() {
    let expected = [4usize, 4, 4, 6];
    let mut all11 = 0usize;
    for (ti, task) in TASKS.iter().enumerate() {
        let mut splits = 0usize;
        for held in &E416_PARTITIONS[3] {
            let train = train_for(held);
            for &inner_held in &train {
                let inner: Vec<usize> =
                    train.iter().copied().filter(|&c| c != inner_held).collect();
                let scores = candidate_scores(*task, &inner);
                let min = scores.iter().copied().fold(f64::INFINITY, f64::min);
                let near = scores.iter().filter(|&&v| v <= min + 1e-18).count();
                if near > 1 {
                    splits += 1;
                }
                if near == DICT_LEN {
                    all11 += 1;
                }
            }
        }
        assert_eq!(splits, expected[ti], "task={}", task_tag(*task));
    }
    assert_eq!(all11, 3);
}

#[test]
fn model_seed_family_is_unique_and_isolated_from_e416() {
    let mut seen = HashSet::new();
    for &part in &MODEL_PARTITIONS {
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let ms = model_seed(part, fold, seed);
                assert_ne!(ms, 0);
                assert_ne!(ms, part_seed(part, fold, seed));
                assert!(seen.insert(ms));
            }
        }
    }
    assert_eq!(seen.len(), MODEL_PARTITIONS.len() * FOLDS.len() * SEEDS);
    assert_eq!(model_seed(1, 2, 3), model_seed(1, 2, 3));
    assert_ne!(model_seed(0, 0, 0), model_seed(1, 0, 0));
}
