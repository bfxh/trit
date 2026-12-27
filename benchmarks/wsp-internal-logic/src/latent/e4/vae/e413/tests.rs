use super::super::data::{BITS, CONDITIONS, MODES, condition, target};
use super::super::e412::{
    Features, Model, PriorKind, Task, candidates_for, feature_dim, feature_vec, find_config,
    target_for,
};

fn rank(matrix: &[Vec<f64>]) -> usize {
    let mut m = matrix.to_vec();
    let rows = m.len();
    let cols = m[0].len();
    let mut r = 0usize;
    for c in 0..cols {
        let pivot = (r..rows).find(|&i| m[i][c].abs() > 1e-9);
        let Some(p) = pivot else { continue };
        m.swap(r, p);
        let pv = m[r][c];
        for j in c..cols {
            m[r][j] /= pv;
        }
        for i in 0..rows {
            if i == r {
                continue;
            }
            let f = m[i][c];
            if f.abs() > 1e-12 {
                for j in c..cols {
                    m[i][j] -= f * m[r][j];
                }
            }
        }
        r += 1;
        if r == rows {
            break;
        }
    }
    r
}

fn design(features: Features, conditions: &[usize]) -> Vec<Vec<f64>> {
    conditions
        .iter()
        .map(|&ci| {
            let mut row = vec![1.0f64];
            row.extend(
                feature_vec(&condition(ci), features)
                    .into_iter()
                    .map(f64::from),
            );
            row
        })
        .collect()
}

fn augment(x: &[Vec<f64>], y: &[f64]) -> Vec<Vec<f64>> {
    x.iter()
        .zip(y)
        .map(|(row, &v)| {
            let mut out = row.clone();
            out.push(v);
            out
        })
        .collect()
}

fn target_column(conditions: &[usize], mode: usize, out: usize) -> Vec<f64> {
    conditions
        .iter()
        .map(|&ci| f64::from(target_for(Task::Cubic, ci, mode)[out]))
        .collect()
}

#[test]
fn cubic_candidates_cover_five_configs_per_feature_set() {
    for (features, prefix) in [
        (Features::Raw, "cubic-raw"),
        (Features::Triple, "cubic-tri"),
    ] {
        let cands = candidates_for(Task::Cubic, features);
        assert_eq!(cands.len(), 5);
        let names: Vec<&str> = cands.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(names[0], format!("{prefix}-p0-b1-d1"));
        assert_eq!(names[1], format!("{prefix}-cp-b1-d0"));
        assert_eq!(names[2], format!("{prefix}-cp-b1-d1"));
        assert_eq!(names[3], format!("{prefix}-cn-b1-d0"));
        assert_eq!(names[4], format!("{prefix}-cn-b1-d1"));
        assert!(cands.iter().all(|c| c.residual == 4 && c.bits_aux == 1.5));
        assert_eq!(
            feature_dim(features),
            if features == Features::Raw { 4 } else { 5 }
        );
    }
    assert_eq!(
        find_config(Task::Cubic, PriorKind::CondMlp, 1.5, 1.0).prior,
        PriorKind::CondMlp
    );
}

#[test]
fn cubic_target_is_bijective_per_mode_and_keeps_mode_bits() {
    for mode in 0..MODES {
        let mut first_bits = Vec::new();
        for ci in 0..CONDITIONS {
            let y = target_for(Task::Cubic, ci, mode);
            let base = target(ci, mode);
            assert_eq!(&y[BITS..], &base[BITS..], "mode bits ci={ci} mode={mode}");
            let mut code = 0usize;
            for (k, &v) in y[..BITS].iter().enumerate() {
                assert!(v == 1.0 || v == -1.0, "ci={ci} mode={mode} k={k} v={v}");
                if v > 0.0 {
                    code |= 1 << k;
                }
            }
            first_bits.push(code);
        }
        first_bits.sort_unstable();
        first_bits.dedup();
        assert_eq!(first_bits.len(), CONDITIONS, "mode={mode}");
    }
    for ci in 0..CONDITIONS {
        let mut codes = Vec::new();
        for mode in 0..MODES {
            let y = target_for(Task::Cubic, ci, mode);
            let mut code = 0usize;
            for (k, &v) in y.iter().enumerate() {
                if v > 0.0 {
                    code |= 1 << k;
                }
            }
            codes.push(code);
        }
        codes.sort_unstable();
        codes.dedup();
        assert_eq!(codes.len(), MODES, "ci={ci}");
    }
}

#[test]
fn cubic_terms_need_triple_features_and_are_identifiable_on_each_train_fold() {
    let all: Vec<usize> = (0..CONDITIONS).collect();
    let x_raw = design(Features::Raw, &all);
    let x_cycle = design(Features::Cycle, &all);
    let x_triple = design(Features::Triple, &all);
    assert_eq!(rank(&x_raw), 5);
    assert_eq!(rank(&x_cycle), 9);
    assert_eq!(rank(&x_triple), 6);
    for mode in 0..MODES {
        for out in 0..BITS {
            let y = target_column(&all, mode, out);
            let r_raw = rank(&augment(&x_raw, &y));
            let r_cycle = rank(&augment(&x_cycle, &y));
            let r_triple = rank(&augment(&x_triple, &y));
            match out {
                0 => {
                    assert_eq!(
                        r_raw, 6,
                        "cubic term should leave raw span mode={mode} out={out}"
                    );
                    assert_eq!(
                        r_cycle, 10,
                        "cubic term should leave cycle span mode={mode} out={out}"
                    );
                }
                _ => {
                    assert_eq!(
                        r_raw, 5,
                        "linear term stays in raw span mode={mode} out={out}"
                    );
                }
            }
            assert_eq!(
                r_triple, 6,
                "triple features should span target mode={mode} out={out}"
            );
        }
    }
    for fold in 0..4 {
        let train = super::super::data::train_conditions(fold);
        let x = design(Features::Triple, &train);
        assert_eq!(rank(&x), 6, "triple design rank on fold {fold}");
    }
}

#[test]
fn cubic_condmlp_prior_components_and_sample_are_finite() {
    let cfg = candidates_for(Task::Cubic, Features::Triple)
        .into_iter()
        .find(|c| c.prior == PriorKind::CondMlp && c.denoise == 1.0)
        .expect("config exists");
    let model = Model::new(cfg, 0xE4AD_0001);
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
