//! 多步潜空间 rollout 审计：递归 `g(g(...e(x)))` 预测未来 H 步，
//! 对比状态空间岭自回归、persist、linear-extrap 与 teacher-forcing 参照。
//!
//! 这一步专门回答上一轮报告留下的问题：Lorenz 单步 R² 赢基线，是否只是
//! 一步拟合的侥幸？递归多步后误差如何累积？方差/误差来自潜空间还是读出？

use crate::eval::{Preds, Ridge, fit_ridge, r2_multi};
use crate::model::{Jepa, Mlp};
use crate::rollout_calibrated::rollout_horizon_readout;
use crate::sim::{Dataset, Sample};
use std::collections::BTreeMap;

/// 固定评估的 rollout 步数。
pub const ROLLOUT_HORIZONS: [usize; 6] = [1, 2, 4, 8, 16, 32];

/// 多步 rollout 报告（所有 R² 都在归一化状态空间、测试集滑窗上计算）。
#[derive(Clone, Debug)]
pub struct RolloutReport {
    /// 预测步数。
    pub horizons: Vec<usize>,
    /// JEPA 递归潜空间 rollout：`z_h = g^h(e(x_t))`，用一步读出解码。
    pub jepa: Vec<f64>,
    /// JEPA 正式分支 rollout：h=16/32 在 validation 上比较主 predictor
    /// 与 jump16/jump32，赢者进入正式分支；其余 horizon 走主 predictor。
    /// 全部用同一个一步读出解码。
    pub jepa_branch: Vec<f64>,
    /// JEPA 主 rollout 的逐 horizon calibrated 读出：每个 horizon 在 train/val
    /// 上单独拟合岭读出（val 只用于选正则），test 评估；不使用测试集拟合。
    pub jepa_calibrated: Vec<f64>,
    /// validation 是否选择了 jump16 作为 h16 分支。
    pub branch_jump16: bool,
    /// validation 是否选择了 jump32 作为 h32 分支。
    pub branch_jump32: bool,
    /// JEPA 单步但有真实状态输入（teacher forcing），用于多步误差归因。
    pub jepa_teacher: Vec<f64>,
    /// 状态空间线性岭回归自回归：`x_{t+h} = A^h x_t`（A 在 train 拟合）。
    pub ridge_rollout: Vec<f64>,
    /// 常数 persist。
    pub persist: Vec<f64>,
    /// 初速度 linear-extrap：`x_t + h·(x_t - x_{t-1})`。
    pub linear_extrap: Vec<f64>,
}

fn to_f32(row: &[f64]) -> Vec<f32> {
    row.iter().map(|&v| v as f32).collect()
}

fn groups_of(samples: &[Sample]) -> Vec<Vec<&Sample>> {
    let mut map: BTreeMap<usize, Vec<&Sample>> = BTreeMap::new();
    for sample in samples {
        map.entry(sample.group).or_default().push(sample);
    }
    map.into_values().collect()
}

pub(crate) fn predicted_latents(model: &mut Jepa, samples: &[Sample]) -> Vec<Vec<f32>> {
    samples
        .iter()
        .map(|s| {
            let z = model.encode(&to_f32(&s.x_norm));
            model.predict(&z)
        })
        .collect()
}

/// 在给定样本上计算某条候选路径（kind: 0=主 predictor，1=jump16，2=jump32）
/// 的 h 步 R²，用于 validation 选分支。
fn branch_candidate_score(
    model: &mut Jepa,
    samples: &[Sample],
    h: usize,
    kind: u8,
    readout: &Ridge,
    jump16: &mut Option<Mlp>,
    jump32: &mut Option<Mlp>,
) -> f64 {
    let groups = groups_of(samples);
    let mut truth = Vec::new();
    let mut pred = Vec::new();
    for group in &groups {
        if group.len() < h {
            continue;
        }
        for i in 0..=(group.len() - h) {
            let start = group[i];
            truth.push(group[i + h - 1].y_norm.clone());
            let z0 = model.encode(&to_f32(&start.x_norm));
            let z = match kind {
                1 => {
                    if let Some(j) = jump16.as_mut() {
                        j.forward(&z0)
                    } else {
                        let mut z = z0;
                        for _ in 0..h {
                            z = model.predict(&z);
                        }
                        z
                    }
                }
                2 => {
                    if let Some(j) = jump32.as_mut() {
                        j.forward(&z0)
                    } else {
                        let mut z = z0;
                        for _ in 0..h {
                            z = model.predict(&z);
                        }
                        z
                    }
                }
                _ => {
                    let mut z = z0;
                    for _ in 0..h {
                        z = model.predict(&z);
                    }
                    z
                }
            };
            pred.push(readout.predict(&z.iter().map(|&v| f64::from(v)).collect::<Vec<_>>()));
        }
    }
    r2_multi(&truth, &pred)
}

/// 运行多步 rollout 审计。要求 `dataset.train/val` 是训练分布，`test` 是待评分布。
#[must_use]
pub fn rollout_eval(model: &mut Jepa, dataset: &Dataset) -> RolloutReport {
    let train_x: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.x_norm.clone()).collect();
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_x: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.x_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();

    // JEPA 一步读出：与 audit 的 jepa-readout 同口径（z_hat -> y_norm）。
    let train_z = predicted_latents(model, &dataset.train);
    let val_z = predicted_latents(model, &dataset.val);
    let train_zf: Vec<Vec<f64>> = train_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let val_zf: Vec<Vec<f64>> = val_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let jepa_readout = fit_ridge(&train_zf, &train_y, &val_zf, &val_y);
    // 状态空间岭自回归（一步 x_t -> x_{t+1}，递归 h 次）。
    let ridge_ar = fit_ridge(&train_x, &train_y, &val_x, &val_y);
    let mut jump16 = model.jump16.clone();
    let mut jump32 = model.jump32.clone();
    // 用 validation 决定 h16/h32 是否走跳跃旁路，避免旁路在某个系统上反而更差。
    let branch_jump16 = if jump16.is_some() {
        let main = branch_candidate_score(
            model,
            &dataset.val,
            16,
            0,
            &jepa_readout,
            &mut jump16,
            &mut jump32,
        );
        let jump = branch_candidate_score(
            model,
            &dataset.val,
            16,
            1,
            &jepa_readout,
            &mut jump16,
            &mut jump32,
        );
        jump > main
    } else {
        false
    };
    let calibrated = rollout_horizon_readout(model, dataset, &ROLLOUT_HORIZONS);
    let branch_jump32 = if jump32.is_some() {
        let main = branch_candidate_score(
            model,
            &dataset.val,
            32,
            0,
            &jepa_readout,
            &mut jump16,
            &mut jump32,
        );
        let jump = branch_candidate_score(
            model,
            &dataset.val,
            32,
            2,
            &jepa_readout,
            &mut jump16,
            &mut jump32,
        );
        jump > main
    } else {
        false
    };

    let groups = groups_of(&dataset.test);
    let mut horizons = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut jepa_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut branch_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut teacher_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut ridge_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut persist_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());
    let mut extrap_scores = Vec::with_capacity(ROLLOUT_HORIZONS.len());

    for &h in &ROLLOUT_HORIZONS {
        let mut truth: Vec<Vec<f64>> = Vec::new();
        let mut jepa_pred: Preds = Vec::new();
        let mut branch_pred: Preds = Vec::new();
        let mut teacher_pred: Preds = Vec::new();
        let mut ridge_pred: Preds = Vec::new();
        let mut persist_pred: Preds = Vec::new();
        let mut extrap_pred: Preds = Vec::new();

        for group in &groups {
            let glen = group.len();
            if glen < h {
                continue;
            }
            for i in 0..=(glen - h) {
                let start = group[i];
                let target = &group[i + h - 1].y_norm;
                truth.push(target.clone());
                let dim = start.x_norm.len();

                persist_pred.push(start.x_norm.clone());
                extrap_pred.push(
                    (0..dim)
                        .map(|d| {
                            start.x_norm[d] + h as f64 * (start.x_norm[d] - start.prev_norm[d])
                        })
                        .collect(),
                );

                let mut x_roll = start.x_norm.clone();
                for _ in 0..h {
                    x_roll = ridge_ar.predict(&x_roll);
                }
                ridge_pred.push(x_roll);

                let z0 = model.encode(&to_f32(&start.x_norm));
                let mut z = z0.clone();
                for _ in 0..h {
                    z = model.predict(&z);
                }
                jepa_pred.push(
                    jepa_readout.predict(&z.iter().map(|&v| f64::from(v)).collect::<Vec<_>>()),
                );
                let z_branch = if h == 16 && branch_jump16 {
                    if let Some(j) = jump16.as_mut() {
                        j.forward(&z0)
                    } else {
                        z
                    }
                } else if h == 32 && branch_jump32 {
                    if let Some(j) = jump32.as_mut() {
                        j.forward(&z0)
                    } else {
                        z
                    }
                } else {
                    z
                };
                branch_pred.push(
                    jepa_readout
                        .predict(&z_branch.iter().map(|&v| f64::from(v)).collect::<Vec<_>>()),
                );

                let true_current = &group[i + h - 1].x_norm;
                let z0 = model.encode(&to_f32(true_current));
                let z1 = model.predict(&z0);
                teacher_pred.push(
                    jepa_readout.predict(&z1.iter().map(|&v| f64::from(v)).collect::<Vec<_>>()),
                );
            }
        }

        horizons.push(h);
        jepa_scores.push(r2_multi(&truth, &jepa_pred));
        branch_scores.push(r2_multi(&truth, &branch_pred));
        teacher_scores.push(r2_multi(&truth, &teacher_pred));
        ridge_scores.push(r2_multi(&truth, &ridge_pred));
        persist_scores.push(r2_multi(&truth, &persist_pred));
        extrap_scores.push(r2_multi(&truth, &extrap_pred));
    }

    RolloutReport {
        horizons,
        jepa: jepa_scores,
        jepa_branch: branch_scores,
        jepa_calibrated: calibrated.into_iter().map(|(_, r2)| r2).collect(),
        branch_jump16,
        branch_jump32,
        jepa_teacher: teacher_scores,
        ridge_rollout: ridge_scores,
        persist: persist_scores,
        linear_extrap: extrap_scores,
    }
}

#[cfg(test)]
mod tests {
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
}
