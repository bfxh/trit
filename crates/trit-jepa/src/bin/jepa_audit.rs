//! `jepa_audit`：跑 trit-jepa 的物理轨迹审计并打印可复算表格。

#[path = "jepa_audit/cli.rs"]
mod cli;
#[path = "jepa_audit/report.rs"]
mod report;

use cli::Options;
use report::{print_ood, print_report, print_rollout, print_symbolic};
use trit_jepa::rollout_calibrated::rollout_horizon_readout;
use trit_jepa::train_rollout::train_jepa_rollout;
use trit_jepa::{
    System, build_dataset, build_ood_dataset, rollout_eval, run_symbolic_audit, train_jepa,
};

fn main() {
    let opts = Options::parse();
    println!("# trit-jepa audit（三值 JEPA + 物理轨迹 + trit-symbolic）");
    let mut sir_probe = Vec::new();
    for system in &opts.systems {
        let data = build_dataset(*system);
        let cfg = opts.config(data.dim);
        println!(
            "rollout_train: horizon={} weight={}",
            opts.rollout_horizon, opts.rollout_weight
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
        }
        if *system == System::Sir {
            sir_probe = audited.probe_pred.clone();
        }
    }
    let sym = run_symbolic_audit(&sir_probe, 16);
    print_symbolic(&sym);
}
