//! 多步潜空间 rollout 审计（对比岭自回归、persist、linear-extrap 与 teacher-forcing）。

use crate::eval::{Preds, Ridge, fit_ridge, r2_multi};
use crate::model::{Jepa, Mlp};
use crate::rollout_calibrated::rollout_horizon_readout;
use crate::sim::{Dataset, Sample};
use std::collections::BTreeMap;

mod branch;
pub use crate::rollout_report::{ROLLOUT_HORIZONS, RolloutReport};
pub(crate) use branch::predicted_latents;
use branch::{branch_candidate_score, groups_of, to_f32};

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
mod tests;
