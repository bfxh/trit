use super::super::data::FOLDS;
use super::eval::{Metrics, inner_seed, outer_seed, outer_train, score};
use super::*;

fn matrix_rank(mut rows: Vec<Vec<f64>>) -> usize {
    let cols = rows.first().map_or(0, Vec::len);
    let mut rank = 0usize;
    for col in 0..cols {
        let Some(pivot) = (rank..rows.len()).find(|&i| rows[i][col].abs() > 1e-9) else {
            continue;
        };
        rows.swap(rank, pivot);
        let pv = rows[rank][col];
        for i in (rank + 1)..rows.len() {
            let factor = rows[i][col] / pv;
            if factor.abs() > 1e-12 {
                for j in col..cols {
                    rows[i][j] -= factor * rows[rank][j];
                }
            }
        }
        rank += 1;
        if rank == rows.len() {
            break;
        }
    }
    rank
}

fn feature_rows(conditions: &[usize], features: Features) -> Vec<Vec<f64>> {
    conditions
        .iter()
        .map(|&c| {
            let mut row = vec![1.0f64];
            row.extend(
                feature_vec(&condition(c), features)
                    .into_iter()
                    .map(f64::from),
            );
            row
        })
        .collect()
}

#[test]
fn candidates_are_full_factorial_grid() {
    for task in [Task::Affine, Task::Quadratic] {
        let cands = candidates(task);
        assert_eq!(cands.len(), 8, "task={task:?}");
        let names: std::collections::HashSet<&str> =
            cands.iter().map(|cfg| cfg.name.as_str()).collect();
        assert_eq!(names.len(), 8);
        let expected_features = if task == Task::Affine {
            Features::Raw
        } else {
            Features::Cycle
        };
        for cfg in &cands {
            assert_eq!(cfg.task, task);
            assert_eq!(cfg.features, expected_features);
            assert_eq!(cfg.residual, 4);
            assert!(cfg.bits_aux == 0.0 || cfg.bits_aux == 1.5);
            assert!(cfg.denoise == 0.0 || cfg.denoise == 1.0);
        }
        for prior in [PriorKind::Zero, PriorKind::CondMode] {
            for bits_aux in [0.0f32, 1.5] {
                for denoise in [0.0f32, 1.0] {
                    let found = cands
                        .iter()
                        .filter(|cfg| {
                            cfg.prior == prior && cfg.bits_aux == bits_aux && cfg.denoise == denoise
                        })
                        .count();
                    assert_eq!(
                        found, 1,
                        "task={task:?} prior={prior:?} b={bits_aux} d={denoise}"
                    );
                }
            }
        }
    }
}

#[test]
fn fixed_best_and_p0_configs_exist() {
    for task in [Task::Affine, Task::Quadratic] {
        let best = find_config(task, PriorKind::CondMode, 1.5, 1.0);
        let p0 = find_config(task, PriorKind::Zero, 0.0, 0.0);
        assert_eq!(best.prior, PriorKind::CondMode);
        assert_eq!(best.bits_aux, 1.5);
        assert_eq!(best.denoise, 1.0);
        assert_eq!(p0.prior, PriorKind::Zero);
        assert_eq!(p0.bits_aux, 0.0);
        assert_eq!(p0.denoise, 0.0);
        assert_ne!(best.name, p0.name);
    }
}

#[test]
fn inner_loco_folds_partition_outer_train_without_leakage() {
    for outer in 0..FOLDS.len() {
        let outer_train = outer_train(outer);
        assert_eq!(outer_train.len(), 12);
        for &c in &outer_train {
            assert!(!FOLDS[outer].contains(&c));
        }
        let mut held_seen = std::collections::HashSet::new();
        for &held_c in &outer_train {
            assert!(held_seen.insert(held_c));
            let inner_train: Vec<usize> = outer_train
                .iter()
                .copied()
                .filter(|&c| c != held_c)
                .collect();
            assert_eq!(inner_train.len(), 11);
            assert!(!inner_train.contains(&held_c));
            assert!(!FOLDS[outer].contains(&held_c));
        }
        assert_eq!(held_seen.len(), 12);
    }
}

#[test]
fn seed_families_are_distinct() {
    let mut outer = std::collections::HashSet::new();
    let mut inner = std::collections::HashSet::new();
    for o in 0..4 {
        for s in 0..4 {
            assert!(outer.insert(outer_seed(o, s)), "outer={o} seed={s}");
        }
        for i in 0..12 {
            for s in 0..2 {
                assert!(
                    inner.insert(inner_seed(o, i, s)),
                    "outer={o} inner={i} seed={s}"
                );
            }
        }
    }
    assert_eq!(outer.len(), 16);
    assert_eq!(inner.len(), 96);
    for value in &inner {
        assert!(!outer.contains(value));
    }
}

#[test]
fn cycle_design_rank_stays_9_on_outer_and_loco_inner_training() {
    for outer in 0..FOLDS.len() {
        let outer_train = outer_train(outer);
        assert_eq!(matrix_rank(feature_rows(&outer_train, Features::Cycle)), 9);
        assert_eq!(matrix_rank(feature_rows(&outer_train, Features::Raw)), 5);
        for &held_c in &outer_train {
            let inner_train: Vec<usize> = outer_train
                .iter()
                .copied()
                .filter(|&c| c != held_c)
                .collect();
            assert_eq!(
                matrix_rank(feature_rows(&inner_train, Features::Cycle)),
                9,
                "outer={outer} held={held_c}"
            );
        }
    }
}

#[test]
fn score_is_equal_weight_mean_of_four_headline_metrics() {
    let m = Metrics {
        recon_held: 0.2,
        sample_held: 0.4,
        swap_held: 0.6,
        prior_valid: 0.8,
        ..Default::default()
    };
    assert!((score(&m) - 0.5).abs() < 1e-12);
}
