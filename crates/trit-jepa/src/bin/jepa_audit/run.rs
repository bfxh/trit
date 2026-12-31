//! `jepa_audit` 主流程（从入口拆出以满足模块预算）。

use super::cli::Options;
use super::report::{print_ood, print_report, print_rollout, print_symbolic};
use trit_jepa::rollout_calibrated::{
    rollout_h16_readout, rollout_horizon_readout, rollout_joint_readout,
    rollout_jump16_main_readout, rollout_jump16_readout, rollout_jump32_main_readout,
    rollout_jump32_readout, rollout_l2_readout, rollout_pooled_readout, rollout_zscore_readout,
};
use trit_jepa::train_rollout::train_jepa_rollout;
use trit_jepa::{
    System, build_dataset, build_ood_dataset, rollout_eval, run_symbolic_audit, train_jepa,
};

pub(crate) fn run() {
    let opts = Options::parse();
    println!("# trit-jepa audit（三值 JEPA + 物理轨迹 + trit-symbolic）");
    let mut sir_probe = Vec::new();
    for system in &opts.systems {
        let data = build_dataset(*system);
        let cfg = opts.config(data.dim);
        println!(
            "rollout_train: horizon={} weight={} curriculum={} scheduled_sampling={} cov_weight={} ema_decay={} residual={} hdecay={} hpower={} readout={} fixed_readout={} h16_readout={} jump16={} jump16_ro={} jump16_mro={} jump16_res={} jump32={} jump32_ro={} jump32_mro={} jump32_res={} fixed_h16={} tail_boost={} latent_norm={}",
            opts.rollout_horizon,
            opts.rollout_weight,
            cfg.rollout.curriculum,
            cfg.rollout.scheduled_sampling,
            cfg.rollout.cov_weight,
            cfg.rollout.ema_decay,
            cfg.rollout.residual_predictor,
            cfg.rollout.horizon_decay,
            cfg.rollout.horizon_power,
            cfg.readout.readout_weight,
            cfg.readout.fixed_readout_weight,
            cfg.readout.h16_readout_weight,
            cfg.readout.jump16_weight,
            cfg.readout.jump16_readout_weight,
            cfg.readout.jump16_main_readout_weight,
            cfg.readout.jump16_residual,
            cfg.readout.jump32_weight,
            cfg.readout.jump32_readout_weight,
            cfg.readout.jump32_main_readout_weight,
            cfg.readout.jump32_residual,
            cfg.readout.fixed_readout_h16_scale,
            cfg.readout.fixed_readout_tail_only,
            cfg.rollout.latent_norm
        );
        let (mut model, train_report) = if opts.rollout_enabled() {
            train_jepa_rollout(&data, &cfg, opts.rollout_horizon, opts.rollout_weight)
        } else {
            train_jepa(&data, &cfg)
        };
        let audited = trit_jepa::eval::audit(&mut model, &data);
        print_report(*system, &audited, &train_report, &cfg);
        print_rollout(&rollout_eval(&mut model, &data));
        let cal = rollout_horizon_readout(&mut model, &data, &[1, 2, 4, 8, 16, 32]);
        let cal_line: Vec<String> = cal.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
        println!("calibrated-readout R² by horizon: {}", cal_line.join(" "));
        let pooled = rollout_pooled_readout(&mut model, &data, &[1, 2, 4, 8, 16, 32]);
        let pooled_line: Vec<String> = pooled.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
        println!(
            "pooled-multihorizon-readout R² by horizon: {}",
            pooled_line.join(" ")
        );
        for (name, vals) in [
            (
                "l2-readout",
                rollout_l2_readout(&mut model, &data, &[1, 2, 4, 8, 16, 32]),
            ),
            (
                "zscore-readout",
                rollout_zscore_readout(&mut model, &data, &[1, 2, 4, 8, 16, 32]),
            ),
        ] {
            let line: Vec<String> = vals.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
            println!("{name} R² by horizon: {}", line.join(" "));
        }
        if let Some(joint) = rollout_joint_readout(&mut model, &data, &[1, 2, 4, 8, 16, 32]) {
            let joint_line: Vec<String> =
                joint.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
            println!("joint-readout R² by horizon: {}", joint_line.join(" "));
        }
        if let Some(v) = rollout_h16_readout(&mut model, &data) {
            println!("h16-readout R²: {v:.4}");
        }
        if let Some((fixed_r2, cal_r2)) = rollout_jump16_readout(&mut model, &data) {
            println!("jump16-readout R²: fixed={fixed_r2:.4} calibrated={cal_r2:.4}");
        }
        if let Some(v) = rollout_jump16_main_readout(&mut model, &data, &[16, 32]) {
            let s: Vec<String> = v.iter().map(|(h, r)| format!("{h}:{r:.4}")).collect();
            println!("rollout-jump16-main-readout R² by horizon: {}", s.join(" "));
        }
        if let Some((fixed_r2, cal_r2)) = rollout_jump32_readout(&mut model, &data) {
            println!("jump32-readout R²: fixed={fixed_r2:.4} calibrated={cal_r2:.4}");
        }
        if let Some(r) = rollout_jump32_main_readout(&mut model, &data) {
            println!("jump32-main-rollout readout h32 R²: {r:.4}");
        }
        if opts.run_ood {
            let ood_data = build_ood_dataset(*system);
            let ood_report = trit_jepa::eval::audit(&mut model, &ood_data);
            let ood_roll = rollout_eval(&mut model, &ood_data);
            print_ood(*system, &ood_report, &ood_roll);
            let ood_cal = rollout_horizon_readout(&mut model, &ood_data, &[1, 2, 4, 8, 16, 32]);
            let ood_line: Vec<String> =
                ood_cal.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
            println!(
                "OOD calibrated-readout R² by horizon: {}",
                ood_line.join(" ")
            );
            for (name, vals) in [
                (
                    "OOD l2-readout",
                    rollout_l2_readout(&mut model, &ood_data, &[1, 2, 4, 8, 16, 32]),
                ),
                (
                    "OOD zscore-readout",
                    rollout_zscore_readout(&mut model, &ood_data, &[1, 2, 4, 8, 16, 32]),
                ),
            ] {
                let line: Vec<String> = vals.iter().map(|(h, v)| format!("{h}:{v:.4}")).collect();
                println!("{name} R² by horizon: {}", line.join(" "));
            }
            let ood_pooled = rollout_pooled_readout(&mut model, &ood_data, &[1, 2, 4, 8, 16, 32]);
            let ood_pooled_line: Vec<String> = ood_pooled
                .iter()
                .map(|(h, v)| format!("{h}:{v:.4}"))
                .collect();
            println!(
                "OOD pooled-multihorizon-readout R² by horizon: {}",
                ood_pooled_line.join(" ")
            );
            if let Some(ood_joint) =
                rollout_joint_readout(&mut model, &ood_data, &[1, 2, 4, 8, 16, 32])
            {
                let ood_joint_line: Vec<String> = ood_joint
                    .iter()
                    .map(|(h, v)| format!("{h}:{v:.4}"))
                    .collect();
                println!(
                    "OOD joint-readout R² by horizon: {}",
                    ood_joint_line.join(" ")
                );
            }
            if let Some(v) = rollout_h16_readout(&mut model, &ood_data) {
                println!("OOD h16-readout R²: {v:.4}");
            }
            if let Some((fixed_r2, cal_r2)) = rollout_jump16_readout(&mut model, &ood_data) {
                println!("OOD jump16-readout R²: fixed={fixed_r2:.4} calibrated={cal_r2:.4}");
            }
            if let Some(v) = rollout_jump16_main_readout(&mut model, &ood_data, &[16, 32]) {
                let s: Vec<String> = v.iter().map(|(h, r)| format!("{h}:{r:.4}")).collect();
                println!(
                    "OOD rollout-jump16-main-readout R² by horizon: {}",
                    s.join(" ")
                );
            }
            if let Some((fixed_r2, cal_r2)) = rollout_jump32_readout(&mut model, &ood_data) {
                println!("OOD jump32-readout R²: fixed={fixed_r2:.4} calibrated={cal_r2:.4}");
            }
            if let Some(r) = rollout_jump32_main_readout(&mut model, &ood_data) {
                println!("OOD jump32-main-rollout readout h32 R²: {r:.4}");
            }
        }
        if *system == System::Sir {
            sir_probe = audited.probe_pred.clone();
        }
    }
    let sym = run_symbolic_audit(&sir_probe, 16);
    print_symbolic(&sym);
}
