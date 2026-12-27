use std::collections::HashSet;

use super::super::data::{CONDITIONS, FOLDS, SEEDS};
use super::super::e412::spec::task_tag;
use super::super::e412::{Features, Task};
use super::super::e414::{design, matrix_rank};
use super::super::e415::{
    DICT_LEN, TASKS, dict_tag, nested_selection, select_candidates, task_oracle_features, task_term,
};
use super::{PARTITION_TAGS, PARTITIONS, part_seed, train_for};

#[test]
fn partitions_cover_every_condition_exactly_once() {
    assert_eq!(PARTITIONS[0], FOLDS);
    assert_eq!(PARTITIONS.len(), PARTITION_TAGS.len());
    let mut unique = HashSet::new();
    for (pi, part) in PARTITIONS.iter().enumerate() {
        let mut flat: Vec<usize> = part.iter().flatten().copied().collect();
        flat.sort_unstable();
        assert_eq!(flat, (0..CONDITIONS).collect::<Vec<_>>(), "partition {pi}");
        unique.insert(part);
    }
    assert_eq!(unique.len(), PARTITIONS.len());
    for part in &PARTITIONS {
        for held in part {
            let train = train_for(held);
            assert_eq!(train.len(), 12);
            assert!(held.iter().all(|c| !train.contains(c)));
        }
    }
}

#[test]
fn fold_alias_is_specific_to_p0_coset_and_tri123() {
    for (pi, part) in PARTITIONS.iter().enumerate() {
        for task in TASKS {
            let oracle_idx = 7 + task_term(task);
            let oracle = task_oracle_features(task);
            for held in part {
                let train = train_for(held);
                let selection = select_candidates(task, &train);
                let nested = nested_selection(task, &train);
                let tag = format!(
                    "partition={} task={} fold={held:?}",
                    PARTITION_TAGS[pi],
                    task_tag(task)
                );
                assert_eq!(nested.chosen, selection.chosen, "nested mismatch {tag}");
                assert_eq!(nested.inner_folds, 12, "{tag}");
                assert_eq!(nested.votes.iter().sum::<usize>(), 12, "{tag}");
                if pi == 0 && task == Task::Cubic123 {
                    assert_eq!(dict_tag(selection.chosen), "raw", "{tag}");
                    assert!(selection.sse < 1e-18, "{tag} sse={:.3e}", selection.sse);
                    assert!(selection.runner_sse < 1e-18, "{tag}");
                    assert_eq!(selection.rank, 5, "{tag}");
                    assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5, "{tag}");
                    assert_eq!(matrix_rank(&design(oracle, &train)), 5, "{tag}");
                    assert_eq!(nested.votes[0], 12, "{tag}");
                } else {
                    assert_eq!(selection.chosen, oracle_idx, "{tag}");
                    assert!(selection.sse < 1e-18, "{tag} sse={:.3e}", selection.sse);
                    assert!(selection.runner_sse > 1.0, "{tag}");
                    assert_eq!(selection.rank, 6, "{tag}");
                    assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5, "{tag}");
                    assert_eq!(matrix_rank(&design(oracle, &train)), 6, "{tag}");
                }
            }
        }
    }
}

#[test]
fn p1_p2_nested_votes_are_unanimous_while_p3_mixed_splits_some_inner_votes() {
    let all: Vec<usize> = (0..CONDITIONS).collect();
    for (pi, part) in PARTITIONS.iter().enumerate() {
        for task in TASKS {
            let oracle_idx = 7 + task_term(task);
            let mut votes = [0usize; DICT_LEN];
            for held in part {
                let train = train_for(held);
                let nested = nested_selection(task, &train);
                for (total, inner) in votes.iter_mut().zip(&nested.votes) {
                    *total += inner;
                }
            }
            assert_eq!(votes.iter().sum::<usize>(), 48);
            if pi == 1 || pi == 2 {
                assert_eq!(votes[oracle_idx], 48, "partition {pi} task {task:?}");
            }
            if pi == 3 {
                assert!(
                    votes.iter().filter(|&&v| v > 0).count() > 1,
                    "p3 mixed must show some split inner votes for task {task:?}"
                );
                assert!(votes[oracle_idx] >= 42, "p3 task {task:?} votes={votes:?}");
            }
        }
    }
    let full_rank = matrix_rank(&design(task_oracle_features(Task::Cubic123), &all));
    assert_eq!(full_rank, 6);
}

#[test]
fn partition_seed_family_isolates_partition_fold_and_seed() {
    let mut seen = HashSet::new();
    for part in 0..PARTITIONS.len() {
        for fold in 0..FOLDS.len() {
            for seed in 0..SEEDS {
                let ms = part_seed(part, fold, seed);
                assert_ne!(ms, 0);
                assert!(seen.insert(ms), "duplicate seed at {part}/{fold}/{seed}");
            }
        }
    }
    assert_eq!(seen.len(), PARTITIONS.len() * FOLDS.len() * SEEDS);
    assert_ne!(part_seed(0, 0, 0), part_seed(1, 0, 0));
    assert_eq!(part_seed(2, 3, 1), part_seed(2, 3, 1));
}
