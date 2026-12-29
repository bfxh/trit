use super::*;
use crate::eval::audit;
use crate::model::TrainConfig;
use crate::sim::{System, build_dataset};
use crate::train::train_jepa;

#[test]
fn branch_without_jumps_equals_main() {
    let data = build_dataset(System::Oscillator);
    let cfg = TrainConfig {
        epochs: 8,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    let (mut model, _) = train_jepa(&data, &cfg);
    let roll = rollout_eval(&mut model, &data);
    assert!(!roll.branch_jump16);
    assert!(!roll.branch_jump32);
    for (a, b) in roll.jepa.iter().zip(&roll.jepa_branch) {
        assert!((a - b).abs() < 1e-12, "branch {b} vs main {a}");
    }
    assert_eq!(roll.jepa_calibrated.len(), roll.horizons.len());
    assert!((roll.jepa_calibrated[0] - roll.jepa[0]).abs() < 1e-9);
}

#[test]
fn rollout_horizon_one_matches_audit_jepa_readout() {
    let data = build_dataset(System::Oscillator);
    let cfg = TrainConfig {
        epochs: 12,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        lr: 0.01,
        ..TrainConfig::default_for(data.dim)
    };
    let (mut model, _) = train_jepa(&data, &cfg);
    let report = audit(&mut model, &data);
    let jepa_one = report
        .methods
        .iter()
        .find(|m| m.name == "jepa-readout")
        .expect("jepa-readout 存在")
        .r2;
    let roll = rollout_eval(&mut model, &data);
    assert_eq!(roll.horizons[0], 1);
    assert!(
        (roll.jepa[0] - jepa_one).abs() < 1e-9,
        "rollout h=1 {} vs audit {}",
        roll.jepa[0],
        jepa_one
    );
    assert!((roll.jepa_branch[0] - roll.jepa[0]).abs() < 1e-9);
    assert!(roll.jepa.iter().all(|v| v.is_finite()));
    assert!(roll.jepa_branch.iter().all(|v| v.is_finite()));
    assert!(roll.ridge_rollout.iter().all(|v| v.is_finite()));
}
