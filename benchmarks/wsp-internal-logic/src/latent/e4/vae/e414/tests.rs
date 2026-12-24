use super::super::data::{CONDITIONS, MODES, condition, train_conditions};
use super::super::e412::spec::feature_tag;
use super::super::e412::{
    Features, Model, PriorKind, Task, candidates_for, feature_dim, feature_vec,
};
use super::{CANDIDATE_COUNT, candidate_features, design, matrix_rank, selected_candidate};

fn mono3(c: &[f32], indices: (usize, usize, usize)) -> f32 {
    let (i, j, k) = indices;
    c[i] * c[j] * c[k]
}

#[test]
fn candidate_dictionary_and_feature_vectors_are_consistent() {
    assert_eq!(CANDIDATE_COUNT, 10);
    let tags: Vec<&str> = (0..CANDIDATE_COUNT)
        .map(|i| feature_tag(candidate_features(i)))
        .collect();
    assert_eq!(
        tags,
        [
            "p01", "p02", "p03", "p12", "p13", "p23", "tri012", "tri013", "tri023", "tri123"
        ]
    );
    for i in 0..CANDIDATE_COUNT {
        assert_eq!(feature_dim(candidate_features(i)), 5);
    }
    assert_eq!(feature_dim(Features::Raw), 4);
    assert_eq!(feature_dim(Features::Triple), 5);
    assert_eq!(feature_dim(Features::AllTriple), 8);

    let c = condition(5);
    assert_eq!(feature_vec(&c, Features::Raw).len(), 4);
    assert_eq!(feature_vec(&c, Features::Pair(0)).len(), 5);
    assert_eq!(
        feature_vec(&c, Features::Pair(0))[4],
        c[0] * c[1],
        "Pair(0) is c0c1"
    );
    assert_eq!(
        feature_vec(&c, Features::TripleTerm(3))[4],
        c[1] * c[2] * c[3],
        "TripleTerm(3) is c1c2c3"
    );
    assert_eq!(
        feature_vec(&c, Features::Triple),
        feature_vec(&c, candidate_features(6)),
        "dictionary index 6 must match oracle Triple c0c1c2"
    );
    let all = feature_vec(&c, Features::AllTriple);
    assert_eq!(all.len(), 8);
    assert_eq!(
        &all[4..],
        &[
            c[0] * c[1] * c[2],
            c[0] * c[1] * c[3],
            c[0] * c[2] * c[3],
            c[1] * c[2] * c[3]
        ]
    );

    let cands = candidates_for(Task::Cubic, Features::AllTriple);
    assert_eq!(cands.len(), 5);
    assert!(cands.iter().all(|cfg| cfg.features == Features::AllTriple));
    assert_eq!(cands[0].name, "cubic-alltri-p0-b1-d1");
    assert_eq!(cands[2].name, "cubic-alltri-cp-b1-d1");
    assert_eq!(cands[4].name, "cubic-alltri-cn-b1-d1");
}

#[test]
fn training_only_selection_recovers_c0c1c2_on_every_fold() {
    for fold in 0..4 {
        let (chosen, sse, runner_up, rank) = selected_candidate(fold);
        let selected = candidate_features(chosen);
        assert_eq!(
            feature_tag(selected),
            "tri012",
            "fold={fold} must select c0c1c2"
        );
        assert!(sse < 1e-18, "fold={fold} exact linear fit sse={sse}");
        let (runner_idx, runner_sse) = runner_up.expect("runner-up exists");
        assert_ne!(runner_idx, chosen);
        assert!(runner_sse > 1.0, "fold={fold} runner-up sse={runner_sse}");
        assert_eq!(rank, 6, "selected design must be full rank on fold {fold}");
        for ci in 0..CONDITIONS {
            assert_eq!(
                feature_vec(&condition(ci), selected),
                feature_vec(&condition(ci), Features::Triple),
                "selected feature must match oracle on all conditions ci={ci}"
            );
        }
    }
}

#[test]
fn all_triple_design_is_full_rank_on_all_conditions_but_deficient_per_fold() {
    let all: Vec<usize> = (0..CONDITIONS).collect();
    let full = design(Features::AllTriple, &all);
    assert_eq!(full[0].len(), 9);
    assert_eq!(matrix_rank(&full), 9);
    for fold in 0..4 {
        let train = train_conditions(fold);
        let x = design(Features::AllTriple, &train);
        assert_eq!(x[0].len(), 9);
        assert_eq!(matrix_rank(&x), 7, "AllTriple rank on fold {fold}");
        let x_selected = design(Features::Triple, &train);
        assert_eq!(
            matrix_rank(&x_selected),
            6,
            "oracle Triple rank on fold {fold}"
        );
    }
    assert_eq!(
        mono3(&condition(13), (0, 1, 2)),
        condition(13)[0] * condition(13)[1] * condition(13)[2]
    );
}

#[test]
fn new_feature_variants_support_finite_condmlp_prior_and_deterministic_sampling() {
    for (offset, features) in [
        Features::Pair(0),
        Features::TripleTerm(3),
        Features::AllTriple,
    ]
    .into_iter()
    .enumerate()
    {
        let cfg = candidates_for(Task::Cubic, features)
            .into_iter()
            .find(|c| c.prior == PriorKind::CondMlp && c.denoise == 1.0)
            .expect("config exists");
        let model = Model::new(cfg, 0xE4AE_0001 + offset as u64);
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
