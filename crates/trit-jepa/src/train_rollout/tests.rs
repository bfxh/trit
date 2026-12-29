use super::*;
use crate::sim::{System, build_dataset};

#[test]
fn horizon_one_matches_plain_training() {
    let data = build_dataset(System::Sir);
    let cfg = TrainConfig {
        epochs: 3,
        hidden: 8,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    let (mut a, ra) = train_jepa(&data, &cfg);
    let (mut b, rb) = train_jepa_rollout(&data, &cfg, 1, 1.0);
    assert_eq!(ra.steps, rb.steps);
    let s = &data.test[0];
    let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
    let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
    assert!((a.latent_cos(&x, &y) - b.latent_cos(&x, &y)).abs() < 1e-7);
}

#[test]
fn rollout_training_is_finite_and_records_steps() {
    let data = build_dataset(System::Lorenz);
    let cfg = TrainConfig {
        epochs: 4,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    let (_, report) = train_jepa_rollout(&data, &cfg, 4, 1.0);
    assert!(report.steps > 0);
    assert!(report.latent_cos.is_finite());
    assert!(report.total_loss.is_finite());
}

#[test]
fn stabilizers_are_finite_with_curriculum_scheduled_sampling_and_cov() {
    let data = build_dataset(System::Lorenz);
    let mut cfg = TrainConfig {
        epochs: 6,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    cfg.rollout.cov_weight = 0.5;
    cfg.rollout.scheduled_sampling = 0.5;
    cfg.rollout.curriculum = true;
    let (_, report) = train_jepa_rollout(&data, &cfg, 8, 2.0);
    assert!(report.steps > 0);
    assert!(report.latent_cos.is_finite());
    assert!(report.var_loss.is_finite());
    assert!(report.total_loss.is_finite());
}

#[test]
fn horizon_weights_decay_and_polynomial_modes() {
    let base_cfg = TrainConfig::default_for(3);
    let mut exp_cfg = base_cfg.clone();
    exp_cfg.rollout.horizon_decay = 0.2;
    let exp = horizon_weights(&exp_cfg, 16, 4.0);
    let base = 4.0 / 3.0;
    for &w in &exp[2..=4] {
        assert!((w - base).abs() < 1e-6);
    }
    assert!(exp[8] < exp[4] && exp[16] < exp[8] && exp[16] > 0.0);

    let mut pow_cfg = base_cfg;
    pow_cfg.rollout.horizon_power = 1.0;
    let pow = horizon_weights(&pow_cfg, 16, 4.0);
    assert!((pow[8] - base * 0.5).abs() < 1e-6);
    assert!((pow[16] - base * 0.25).abs() < 1e-6);
}

#[test]
fn per_horizon_readout_heads_train_finite() {
    let data = build_dataset(System::Lorenz);
    let mut cfg = TrainConfig {
        epochs: 4,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    cfg.readout.readout_weight = 0.5;
    let (_, report) = train_jepa_rollout(&data, &cfg, 8, 2.0);
    assert!(report.steps > 0);
    assert!(report.total_loss.is_finite());
}

#[test]
fn joint_fixed_readout_is_trained_and_saved() {
    let data = build_dataset(System::Lorenz);
    let mut cfg = TrainConfig {
        epochs: 4,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    cfg.readout.fixed_readout_weight = 0.5;
    let (model, report) = train_jepa_rollout(&data, &cfg, 4, 2.0);
    assert!(model.joint_readout.is_some());
    assert!(report.total_loss.is_finite());
}

#[test]
fn latent_norm_keeps_unit_norm_and_trains_finite() {
    let data = build_dataset(System::Lorenz);
    let mut cfg = TrainConfig {
        epochs: 4,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    cfg.rollout.latent_norm = true;
    let (mut model, report) = train_jepa_rollout(&data, &cfg, 4, 2.0);
    assert!(report.total_loss.is_finite());
    let s = &data.test[0];
    let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
    let z = model.encode(&x);
    let n0: f32 = z.iter().map(|v| v * v).sum::<f32>().sqrt();
    let z1 = model.predict(&z);
    let n1: f32 = z1.iter().map(|v| v * v).sum::<f32>().sqrt();
    assert!((n0 - 1.0).abs() < 1e-4, "encode norm={n0}");
    assert!((n1 - 1.0).abs() < 1e-4, "predict norm={n1}");
}

#[test]
fn jump16_predictor_is_saved_and_trains_finite() {
    let data = build_dataset(System::Lorenz);
    let mut cfg = TrainConfig {
        epochs: 2,
        hidden: 12,
        latent: 4,
        batch_size: 32,
        ..TrainConfig::default_for(data.dim)
    };
    cfg.readout.jump16_weight = 0.5;
    let (model, report) = train_jepa_rollout(&data, &cfg, 16, 2.0);
    assert!(model.jump16.is_some());
    assert!(report.total_loss.is_finite());
}

#[test]
fn windows_align_with_rollout_targets() {
    let data = build_dataset(System::Oscillator);
    let windows = build_windows(&data.train, 4);
    let first = &windows[0];
    let s0 = &data.train[0];
    assert_eq!(first.x, to_f32(&s0.x_norm));
    assert_eq!(first.targets[0], to_f32(&s0.y_norm));
    assert_eq!(first.targets[1], to_f32(&data.train[1].y_norm));
}
