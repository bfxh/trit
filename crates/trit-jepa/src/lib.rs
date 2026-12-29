//! 最小 JEPA 潜空间预测实验（实验层，`publish = false`）。
//!
//! 目标：在物理轨迹上跑可复算的三值 JEPA 小核，按 `unified-world-audit` R1–R12 验收：
//! 基线/双币种/方差分解/探针/多步 rollout/OOD；`trit-symbolic` 精确验算；
//! 边界：最小实验核，不是视频/高维 JEPA，三值 MLP 只验证接口与协议。

#![forbid(unsafe_code)]
#![deny(missing_docs)]
mod dynamics;
pub mod eval;
pub mod model;
pub mod ood;
pub mod rollout;
pub mod rollout_calibrated;
mod rollout_report;
pub mod sim;
pub mod symbolic;
pub mod train;
pub mod train_rollout;

pub use eval::{AuditReport, MethodScore, ProbeScore, audit};
pub use model::{Jepa, TrainConfig};
pub use ood::build_ood_dataset;
pub use rollout::{ROLLOUT_HORIZONS, RolloutReport, rollout_eval};
pub use sim::{Dataset, Sample, System, build_dataset};
pub use symbolic::{SymbolicReport, run_symbolic_audit};
pub use train::{TrainReport, train_jepa};

/// 运行一个系统的完整 pipeline，返回可供 CLI 输出的报告。
#[must_use]
pub fn run_system(system: System, cfg: &TrainConfig) -> (AuditReport, TrainReport) {
    let data = build_dataset(system);
    let (mut model, train_report) = train_jepa(&data, cfg);
    let report = audit(&mut model, &data);
    (report, train_report)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn end_to_end_small_sir_run_produces_finite_metrics() {
        let cfg = TrainConfig {
            epochs: 12,
            hidden: 12,
            latent: 4,
            batch_size: 32,
            lr: 0.01,
            ..TrainConfig::default_for(3)
        };
        let (report, train_report) = run_system(System::Sir, &cfg);
        assert!(train_report.steps > 0);
        assert!(report.train_cos.is_finite() && report.test_cos.is_finite());
        assert!(report.test_cos > 0.3, "test_cos={}", report.test_cos);
        for m in &report.methods {
            assert!(m.r2.is_finite(), "{} R²={}", m.name, m.r2);
        }
        assert!(report.probe.mean_r2.is_finite());
    }
}
