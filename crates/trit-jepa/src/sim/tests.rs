use super::*;

#[test]
fn sir_trajectory_conserves_sum_and_is_positive() {
    for k in 0..(TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ) {
        for state in simulate_sir(k) {
            assert!((state[0] + state[1] + state[2] - 1.0).abs() < 1e-12);
            assert!(state.iter().all(|&v| (-1e-15..=1.0 + 1e-12).contains(&v)));
        }
    }
}

#[test]
fn oscillator_stays_on_unit_circle() {
    for k in 0..(TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ) {
        for state in simulate_oscillator(k) {
            let q = state[0] * state[0] + state[1] * state[1];
            assert!((q - 1.0).abs() < 1e-12, "q={q}");
        }
    }
}

#[test]
fn split_is_by_trajectory_and_normalization_fits_train_only() {
    let sir = build_dataset(System::Sir);
    let train_groups: std::collections::BTreeSet<_> = sir.train.iter().map(|s| s.group).collect();
    let val_groups: std::collections::BTreeSet<_> = sir.val.iter().map(|s| s.group).collect();
    let test_groups: std::collections::BTreeSet<_> = sir.test.iter().map(|s| s.group).collect();
    assert!(train_groups.is_disjoint(&val_groups));
    assert!(train_groups.is_disjoint(&test_groups));
    assert!(val_groups.is_disjoint(&test_groups));
    assert_eq!(train_groups.len(), TRAIN_TRAJ);
    assert_eq!(val_groups.len(), VAL_TRAJ);
    assert_eq!(test_groups.len(), TEST_TRAJ);
    // train 归一化后均值应接近 0。
    for d in 0..sir.dim {
        let m: f64 = sir.train.iter().map(|s| s.x_norm[d]).sum::<f64>() / sir.train.len() as f64;
        assert!(m.abs() < 1e-6, "dim {d} mean {m}");
    }
}

#[test]
fn lorenz_is_deterministic_for_same_seed() {
    let a = simulate_lorenz(3);
    let b = simulate_lorenz(3);
    assert_eq!(a, b);
    assert!(a.iter().flatten().all(|v| v.is_finite()));
}
