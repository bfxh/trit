use std::collections::HashSet;

use super::super::data::{CONDITIONS, FOLDS, MODES, condition, train_conditions};
use super::super::e412::spec::task_tag;
use super::super::e412::{
    Features, Model, PriorKind, Task, candidates_for, feature_dim, feature_vec, target_for,
};
use super::super::e414::{design, matrix_rank};
use super::{
    DICT_LEN, TASKS, candidate_scores, dict_features, dict_tag, fresh_seed, nested_selection,
    select_candidates, task_oracle_features, task_term,
};

#[test]
fn all_four_cubic_targets_are_per_mode_bijections() {
    let tags = ["cubic", "cubic013", "cubic023", "cubic123"];
    for (ti, task) in TASKS.iter().enumerate() {
        assert_eq!(task_tag(*task), tags[ti]);
        for mode in 0..MODES {
            let mut seen = HashSet::new();
            for ci in 0..CONDITIONS {
                let y = target_for(*task, ci, mode);
                let key: Vec<u8> = y.iter().map(|&v| u8::from(v > 0.0)).collect();
                seen.insert(key);
                for k in 0..3 {
                    let expected = if (mode >> k) & 1 == 1 { 1.0 } else { -1.0 };
                    assert_eq!(y[4 + k], expected, "mode signature bit {k}");
                }
            }
            assert_eq!(
                seen.len(),
                CONDITIONS,
                "task={} mode={mode} must be a 16-point bijection",
                tags[ti]
            );
        }
    }
}

#[test]
fn dictionary_order_and_oracle_feature_mapping_are_consistent() {
    assert_eq!(DICT_LEN, 11);
    let tags: Vec<&str> = (0..DICT_LEN).map(dict_tag).collect();
    assert_eq!(
        tags,
        [
            "raw", "p01", "p02", "p03", "p12", "p13", "p23", "tri012", "tri013", "tri023", "tri123"
        ]
    );
    for i in 0..DICT_LEN {
        let expected_dim = if i == 0 { 4 } else { 5 };
        assert_eq!(feature_dim(dict_features(i)), expected_dim);
    }
    for (k, task) in TASKS.iter().enumerate() {
        assert_eq!(task_term(*task), k);
        assert_eq!(
            task_oracle_features(*task),
            Features::TripleTerm(k),
            "oracle feature for task {k}"
        );
    }
    let c = condition(5);
    assert_eq!(
        feature_vec(&c, task_oracle_features(Task::Cubic123))[4],
        c[1] * c[2] * c[3]
    );
}

#[test]
fn selector_recovers_matching_cubic_terms_and_exposes_tri123_fold_alias() {
    let expected = ["tri012", "tri013", "tri023", "raw"];
    for (k, task) in TASKS.iter().enumerate() {
        let oracle = task_oracle_features(*task);
        let all: Vec<usize> = (0..CONDITIONS).collect();
        assert_eq!(matrix_rank(&design(oracle, &all)), 6);
        for fold in 0..FOLDS.len() {
            let train = train_conditions(fold);
            let selection = select_candidates(*task, &train);
            assert_eq!(
                dict_tag(selection.chosen),
                expected[k],
                "task={k} fold={fold}"
            );
            assert!(
                selection.sse < 1e-18,
                "task={k} fold={fold} chosen sse={:.3e}",
                selection.sse
            );
            let scores = candidate_scores(*task, &train);
            let exact_ties = scores.iter().filter(|&&s| s < 1e-18).count();
            if k < 3 {
                assert!(
                    selection.runner_sse > 1.0,
                    "task={k} fold={fold} runner-up sse={:.3e}",
                    selection.runner_sse
                );
                assert!(scores[0] > 1.0, "raw baseline must fail task {k}");
                assert_eq!(selection.rank, 6);
                assert_eq!(exact_ties, 1, "only the correct term fits exactly");
            } else {
                assert!(selection.runner_sse < 1e-18);
                assert!(scores[0] < 1e-18, "raw baseline aliases tri123");
                assert_eq!(selection.rank, 5, "oracle tri123 adds no fold rank");
                assert!(
                    exact_ties >= 2,
                    "raw and cubic candidates must alias on tri123 folds"
                );
            }
            let nested = nested_selection(*task, &train_conditions(fold));
            assert_eq!(
                nested.chosen, selection.chosen,
                "nested selection must match outer for task={k} fold={fold}"
            );
            assert_eq!(nested.inner_folds, 12);
            assert_eq!(nested.votes[nested.chosen], 12);
            assert_eq!(nested.votes.iter().sum::<usize>(), 12);
            assert!(nested.sum_sse < 1e-18);
        }
    }
}

#[test]
fn oracle_design_rank_drops_only_for_tri123_on_training_folds() {
    let all: Vec<usize> = (0..CONDITIONS).collect();
    assert_eq!(matrix_rank(&design(Features::Raw, &all)), 5);
    for fold in 0..FOLDS.len() {
        let train = train_conditions(fold);
        assert_eq!(matrix_rank(&design(Features::Raw, &train)), 5);
        for (k, task) in TASKS.iter().enumerate() {
            let rank = matrix_rank(&design(task_oracle_features(*task), &train));
            let expected = if k == 3 { 5 } else { 6 };
            assert_eq!(rank, expected, "task={k} fold={fold}");
        }
    }
}

#[test]
fn fresh_family_cubic_variants_support_finite_priors_and_deterministic_sampling() {
    assert_eq!(fresh_seed(0, 0), 0xE4AA_0000 ^ 101);
    assert_ne!(fresh_seed(0, 0), 0xE4A9_0000 ^ 37);
    for (offset, task) in TASKS.iter().enumerate() {
        let features = task_oracle_features(*task);
        let cfg = candidates_for(*task, features)
            .into_iter()
            .find(|cfg| cfg.prior == PriorKind::CondMlp && cfg.denoise == 1.0)
            .expect("CondMlp config exists");
        let model = Model::new(cfg, fresh_seed(0, offset));
        let c = condition(5);
        let (means, lvs) = model.prior_components(&c);
        assert_eq!(means.len(), MODES * 4);
        assert!(means.iter().all(|v| v.is_finite()));
        assert!(lvs.iter().all(|v| v.is_finite() && *v >= -4.0 && *v <= 2.0));
        let mut r1 = 777u64;
        let mut r2 = 777u64;
        let s1 = model.prior_sample_for(&c, 3, &mut r1);
        let s2 = model.prior_sample_for(&c, 3, &mut r2);
        assert_eq!(s1, s2);
        assert_eq!(s1.len(), 4);
        assert!(s1.iter().all(|v| v.is_finite()));
    }
}
