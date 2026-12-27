use super::prior::PriorMlp;
use super::*;

#[test]
fn candidates_cover_five_configs_per_task() {
    for task in [Task::Affine, Task::Quadratic] {
        let cands = candidates(task);
        assert_eq!(cands.len(), 5);
        let names: Vec<&str> = cands.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(
            names[0],
            if task == Task::Affine {
                "affine-raw-p0-b1-d1"
            } else {
                "quad-cycle-p0-b1-d1"
            }
        );
        assert_eq!(
            names[1],
            if task == Task::Affine {
                "affine-raw-cp-b1-d0"
            } else {
                "quad-cycle-cp-b1-d0"
            }
        );
        assert_eq!(
            names[2],
            if task == Task::Affine {
                "affine-raw-cp-b1-d1"
            } else {
                "quad-cycle-cp-b1-d1"
            }
        );
        assert_eq!(
            names[3],
            if task == Task::Affine {
                "affine-raw-cn-b1-d0"
            } else {
                "quad-cycle-cn-b1-d0"
            }
        );
        assert_eq!(
            names[4],
            if task == Task::Affine {
                "affine-raw-cn-b1-d1"
            } else {
                "quad-cycle-cn-b1-d1"
            }
        );
        assert!(cands.iter().all(|c| c.residual == 4 && c.bits_aux == 1.5));
        let mut sorted = names.clone();
        sorted.sort_unstable();
        sorted.dedup();
        assert_eq!(sorted.len(), 5);
    }
    assert_eq!(
        find_config(Task::Affine, PriorKind::CondMlp, 1.5, 0.0).prior,
        PriorKind::CondMlp
    );
}

#[test]
fn condmlp_prior_components_and_sample_are_finite() {
    let cfg = find_config(Task::Affine, PriorKind::CondMlp, 1.5, 1.0);
    let model = Model::new(cfg, 0xE4AC_0001);
    let c = condition(3);
    let (means, lvs) = model.prior_components(&c);
    assert_eq!(means.len(), MODES * 4);
    assert_eq!(lvs.len(), MODES * 4);
    assert!(means.iter().all(|v| v.is_finite()));
    assert!(lvs.iter().all(|v| v.is_finite() && *v >= -4.0 && *v <= 2.0));
    let mut r1 = 12345u64;
    let mut r2 = 12345u64;
    let s1 = model.prior_sample_for(&c, 2, &mut r1);
    let s2 = model.prior_sample_for(&c, 2, &mut r2);
    assert_eq!(s1, s2);
    assert_eq!(s1.len(), 4);
    assert!(s1.iter().all(|v| v.is_finite()));
}

#[test]
fn mlp_backward_changes_outputs() {
    let f = feature_vec(&condition(5), Features::Cycle);
    let mut mlp = PriorMlp::new(f.len(), MODES, 4, 0xE4AC_0002);
    let before = mlp.components(&f);
    let dmeans = vec![0.1f32; MODES * 4];
    let dlvs = vec![-0.05f32; MODES * 4];
    mlp.backward(&f, &dmeans, &dlvs, 0.004, 1);
    let after = mlp.components(&f);
    assert!(before.0 != after.0 || before.1 != after.1);
}

#[test]
fn kl_grads_reduce_to_e4_8_unit_variance_formula() {
    let mu_q = [0.4f32, -0.3];
    let lv_q = [-0.5f32, 0.2];
    let probs = [0.2f32, 0.5, 0.3];
    let prior_m = [0.1f32, -0.2, 0.3, 0.4, -0.5, 0.6];
    let prior_lv = [0.0f32; 6];
    let kl = residual_kl_grads(&mu_q, &lv_q, &probs, &prior_m, &prior_lv, 2);
    for d in 0..2 {
        let mut e1 = 0.0f32;
        let mut e2 = 0.0f32;
        for k in 0..3 {
            let m = prior_m[k * 2 + d];
            e1 += probs[k] * m;
            e2 += probs[k] * m * m;
        }
        let vq = lv_q[d].exp();
        let expect = 0.5 * (mu_q[d] * mu_q[d] - 2.0 * mu_q[d] * e1 + e2 + vq - 1.0 - lv_q[d]);
        assert!(
            (kl.dims[d] - expect).abs() < 1e-5,
            "d={d} got {} want {expect}",
            kl.dims[d]
        );
        assert!((kl.dmu[d] - (mu_q[d] - e1)).abs() < 1e-5);
        assert!((kl.dlogvar[d] - 0.5 * (vq - 1.0)).abs() < 1e-5);
    }
}

#[test]
fn kl_grads_match_finite_differences_with_learned_variance() {
    let mu_q = [0.4f32, -0.3];
    let lv_q = [-0.5f32, 0.2];
    let probs = [0.2f32, 0.5, 0.3];
    let prior_m = [0.1f32, -0.2, 0.3, 0.4, -0.5, 0.6];
    let prior_lv = [-0.7f32, 0.4, -1.1, -0.2, 0.8, 0.1];
    let scalar = |mu: &[f32], lvq: &[f32], pm: &[f32], plv: &[f32]| -> f32 {
        residual_kl_grads(mu, lvq, &probs, pm, plv, 2)
            .dims
            .iter()
            .sum()
    };
    let kl = residual_kl_grads(&mu_q, &lv_q, &probs, &prior_m, &prior_lv, 2);
    let eps = 1e-3f32;
    for i in 0..2 {
        let mut p = mu_q;
        p[i] += eps;
        let mut n = mu_q;
        n[i] -= eps;
        let fd = (scalar(&p, &lv_q, &prior_m, &prior_lv) - scalar(&n, &lv_q, &prior_m, &prior_lv))
            / (2.0 * eps);
        assert!(
            (kl.dmu[i] - fd).abs() < 2e-2,
            "dmu[{i}] {} vs {fd}",
            kl.dmu[i]
        );

        let mut p = lv_q;
        p[i] += eps;
        let mut n = lv_q;
        n[i] -= eps;
        let fd = (scalar(&mu_q, &p, &prior_m, &prior_lv) - scalar(&mu_q, &n, &prior_m, &prior_lv))
            / (2.0 * eps);
        assert!(
            (kl.dlogvar[i] - fd).abs() < 2e-2,
            "dlv[{i}] {} vs {fd}",
            kl.dlogvar[i]
        );
    }
    for i in 0..6 {
        let mut p = prior_m;
        p[i] += eps;
        let mut n = prior_m;
        n[i] -= eps;
        let fd = (scalar(&mu_q, &lv_q, &p, &prior_lv) - scalar(&mu_q, &lv_q, &n, &prior_lv))
            / (2.0 * eps);
        assert!(
            (kl.dprior_m[i] - fd).abs() < 2e-2,
            "dpm[{i}] {} vs {fd}",
            kl.dprior_m[i]
        );

        let mut p = prior_lv;
        p[i] += eps;
        let mut n = prior_lv;
        n[i] -= eps;
        let fd =
            (scalar(&mu_q, &lv_q, &prior_m, &p) - scalar(&mu_q, &lv_q, &prior_m, &n)) / (2.0 * eps);
        assert!(
            (kl.dprior_lv[i] - fd).abs() < 2e-2,
            "dlv_prior[{i}] {} vs {fd}",
            kl.dprior_lv[i]
        );
    }
}
