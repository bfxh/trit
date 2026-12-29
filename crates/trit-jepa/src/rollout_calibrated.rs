//! 逐 horizon 读出的诊断：对每个 H 用该 H 的 train/val rollout latent 单独拟合
//! 岭读出，衡量“滚出来的 latent 里是否还保留可线性解码的未来状态”。
//!
//! 注意：这不是 `rollout_eval` 的默认口径（默认固定使用一步 readout），
//! 而是用来区分“潜空间本身坏了”与“一步 readout 不适配滚出来的 latent”。

use crate::eval::{fit_ridge, r2_multi};
use crate::model::{Jepa, Mlp};
use crate::sim::{Dataset, Sample};
use std::collections::BTreeMap;

/// 对每个 horizon 计算逐 horizon 岭读出的 test R²。
#[must_use]
pub fn rollout_horizon_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Vec<(usize, f64)> {
    let mut out = Vec::with_capacity(horizons.len());
    for &h in horizons {
        let (tx, ty) = collect(model, &dataset.train, h);
        let (vx, vy) = collect(model, &dataset.val, h);
        let (qx, qy) = collect(model, &dataset.test, h);
        let fit = fit_ridge(&tx, &ty, &vx, &vy);
        let pred = fit.predict_all(&qx);
        out.push((h, r2_multi(&qy, &pred)));
    }
    out
}

/// 用所有给定 horizon 的 rollout latent 混合训练一个**共享**的岭读出，
/// 再在每个 horizon 的 test latent 上评估（与 per-horizon 单独读出、fixed 一步读出对比）。
#[must_use]
pub fn rollout_pooled_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Vec<(usize, f64)> {
    let mut train_x = Vec::new();
    let mut train_y = Vec::new();
    let mut val_x = Vec::new();
    let mut val_y = Vec::new();
    let mut tests = Vec::with_capacity(horizons.len());
    for &h in horizons {
        let (tx, ty) = collect(model, &dataset.train, h);
        let (vx, vy) = collect(model, &dataset.val, h);
        let (qx, qy) = collect(model, &dataset.test, h);
        train_x.extend(tx);
        train_y.extend(ty);
        val_x.extend(vx);
        val_y.extend(vy);
        tests.push((h, qx, qy));
    }
    let fit = fit_ridge(&train_x, &train_y, &val_x, &val_y);
    tests
        .into_iter()
        .map(|(h, qx, qy)| (h, r2_multi(&qy, &fit.predict_all(&qx))))
        .collect()
}

/// 用训练时联合学习的共享固定读出（`Jepa::joint_readout`）直接评估各 horizon
/// 的 test R²；没有训练固定读出时返回 `None`。
#[must_use]
pub fn rollout_joint_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Option<Vec<(usize, f64)>> {
    let head = model.joint_readout.clone()?;
    let mut out = Vec::with_capacity(horizons.len());
    for &h in horizons {
        let (qx, qy) = collect(model, &dataset.test, h);
        let pred: Vec<Vec<f64>> = qx
            .iter()
            .map(|z| {
                let zf: Vec<f32> = z.iter().map(|&v| v as f32).collect();
                head.predict(&zf).into_iter().map(f64::from).collect()
            })
            .collect();
        out.push((h, r2_multi(&qy, &pred)));
    }
    Some(out)
}

/// 用独立的 h16 线性读出头直接评估 h16 test R²；没有训练时返回 `None`。
#[must_use]
pub fn rollout_h16_readout(model: &mut Jepa, dataset: &Dataset) -> Option<f64> {
    let head = model.h16_readout.clone()?;
    let (qx, qy) = collect(model, &dataset.test, 16);
    let pred: Vec<Vec<f64>> = qx
        .iter()
        .map(|z| {
            let zf: Vec<f32> = z.iter().map(|&v| v as f32).collect();
            head.predict(&zf).into_iter().map(f64::from).collect()
        })
        .collect();
    Some(r2_multi(&qy, &pred))
}

/// 用独立 h16 跳跃预测器评估 16 步后的状态 R²：返回
/// `(fixed_one_step_readout_r2, calibrated_jump_readout_r2)`；没有训练时返回 None。
#[must_use]
pub fn rollout_jump16_readout(model: &mut Jepa, dataset: &Dataset) -> Option<(f64, f64)> {
    let mut jump = model.jump16.clone()?;
    let (tx, ty) = one_step_latents(model, &dataset.train);
    let (vx, vy) = one_step_latents(model, &dataset.val);
    let fixed = fit_ridge(&tx, &ty, &vx, &vy);
    let (qx, qy) = jump_latents(model, &mut jump, &dataset.test, 16);
    let fixed_r2 = r2_multi(&qy, &fixed.predict_all(&qx));

    let (jtx, jty) = jump_latents(model, &mut jump, &dataset.train, 16);
    let (jvx, jvy) = jump_latents(model, &mut jump, &dataset.val, 16);
    let cal = fit_ridge(&jtx, &jty, &jvx, &jvy);
    let cal_r2 = r2_multi(&qy, &cal.predict_all(&qx));
    Some((fixed_r2, cal_r2))
}

/// 把独立 jump16 接进主 rollout：用主 rollout 同口径的一步读出
/// （`predict(encode(x_t)) -> y_next` 的 ridge）直接评估 jump16，
/// 并在 h=32 上从 jump16 latent 继续用主 predictor 滚 16 步。
/// 返回 `(h, fixed_main_readout_r2)`；无 jump16 时返回 None。
#[must_use]
pub fn rollout_jump16_main_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Option<Vec<(usize, f64)>> {
    let mut jump = model.jump16.clone()?;
    let train_z = crate::rollout::predicted_latents(model, &dataset.train);
    let val_z = crate::rollout::predicted_latents(model, &dataset.val);
    let train_zf: Vec<Vec<f64>> = train_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let val_zf: Vec<Vec<f64>> = val_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();
    let fixed = fit_ridge(&train_zf, &train_y, &val_zf, &val_y);

    let mut groups: BTreeMap<usize, Vec<&Sample>> = BTreeMap::new();
    for s in &dataset.test {
        groups.entry(s.group).or_default().push(s);
    }
    let mut out = Vec::new();
    for &h in horizons {
        if h < 16 {
            continue;
        }
        let mut qx = Vec::new();
        let mut qy = Vec::new();
        for group in groups.values() {
            let glen = group.len();
            if glen < h {
                continue;
            }
            for i in 0..=(glen - h) {
                let start = group[i];
                let target = &group[i + h - 1].y_norm;
                let x0: Vec<f32> = start.x_norm.iter().map(|&v| v as f32).collect();
                let z0 = model.encode(&x0);
                let mut z = jump.forward(&z0);
                for _ in 16..h {
                    z = model.predict(&z);
                }
                let zf: Vec<f64> = z.iter().map(|&v| f64::from(v)).collect();
                qx.push(zf);
                qy.push(target.clone());
            }
        }
        out.push((h, r2_multi(&qy, &fixed.predict_all(&qx))));
    }
    Some(out)
}

/// 独立 h32 跳跃预测器的 target 空间固定一步读出 / calibrated 读出 R²。
#[must_use]
pub fn rollout_jump32_readout(model: &mut Jepa, dataset: &Dataset) -> Option<(f64, f64)> {
    let mut jump = model.jump32.clone()?;
    let (tx, ty) = one_step_latents(model, &dataset.train);
    let (vx, vy) = one_step_latents(model, &dataset.val);
    let fixed = fit_ridge(&tx, &ty, &vx, &vy);
    let (qx, qy) = jump_latents(model, &mut jump, &dataset.test, 32);
    let fixed_r2 = r2_multi(&qy, &fixed.predict_all(&qx));
    let (jtx, jty) = jump_latents(model, &mut jump, &dataset.train, 32);
    let (jvx, jvy) = jump_latents(model, &mut jump, &dataset.val, 32);
    let cal = fit_ridge(&jtx, &jty, &jvx, &jvy);
    let cal_r2 = r2_multi(&qy, &cal.predict_all(&qx));
    Some((fixed_r2, cal_r2))
}

/// 独立 h32 跳跃预测器用主 rollout 一步读出评估（h=32）。
#[must_use]
pub fn rollout_jump32_main_readout(model: &mut Jepa, dataset: &Dataset) -> Option<f64> {
    let mut jump = model.jump32.clone()?;
    let train_z = crate::rollout::predicted_latents(model, &dataset.train);
    let val_z = crate::rollout::predicted_latents(model, &dataset.val);
    let train_zf: Vec<Vec<f64>> = train_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let val_zf: Vec<Vec<f64>> = val_z
        .iter()
        .map(|row| row.iter().map(|&v| f64::from(v)).collect())
        .collect();
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();
    let fixed = fit_ridge(&train_zf, &train_y, &val_zf, &val_y);
    let (qx, qy) = jump_latents(model, &mut jump, &dataset.test, 32);
    Some(r2_multi(&qy, &fixed.predict_all(&qx)))
}

/// L2 归一化 latent 后使用同一个固定一步读出（h1 拟合），用于诊断 SIR 的
/// 长 horizon 尺度漂移问题。
#[must_use]
pub fn rollout_l2_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Vec<(usize, f64)> {
    let train_z = crate::rollout::predicted_latents(model, &dataset.train);
    let val_z = crate::rollout::predicted_latents(model, &dataset.val);
    let train_x: Vec<Vec<f64>> = train_z
        .iter()
        .map(|row| {
            let r: Vec<f64> = row.iter().map(|&v| f64::from(v)).collect();
            l2_row(&r)
        })
        .collect();
    let val_x: Vec<Vec<f64>> = val_z
        .iter()
        .map(|row| {
            let r: Vec<f64> = row.iter().map(|&v| f64::from(v)).collect();
            l2_row(&r)
        })
        .collect();
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();
    let fit = fit_ridge(&train_x, &train_y, &val_x, &val_y);
    let mut out = Vec::with_capacity(horizons.len());
    for &h in horizons {
        let (qx, qy) = collect(model, &dataset.test, h);
        let qn: Vec<Vec<f64>> = qx.iter().map(|r| l2_row(r)).collect();
        out.push((h, r2_multi(&qy, &fit.predict_all(&qn))));
    }
    out
}

fn l2_row(row: &[f64]) -> Vec<f64> {
    let norm = row.iter().map(|&v| v * v).sum::<f64>().sqrt().max(1e-8);
    row.iter().map(|&v| v / norm).collect()
}

/// z-score 标准化 latent（train h1 统计量）后的固定一步读出。
#[must_use]
pub fn rollout_zscore_readout(
    model: &mut Jepa,
    dataset: &Dataset,
    horizons: &[usize],
) -> Vec<(usize, f64)> {
    let train_z = crate::rollout::predicted_latents(model, &dataset.train);
    let val_z = crate::rollout::predicted_latents(model, &dataset.val);
    let d = train_z.first().map_or(0, Vec::len);
    let n = train_z.len().max(1) as f64;
    let mut mean = vec![0.0f64; d];
    for row in &train_z {
        for j in 0..d {
            mean[j] += f64::from(row[j]);
        }
    }
    for m in &mut mean {
        *m /= n;
    }
    let mut var = vec![0.0f64; d];
    for row in &train_z {
        for j in 0..d {
            let diff = f64::from(row[j]) - mean[j];
            var[j] += diff * diff;
        }
    }
    let std: Vec<f64> = var.iter().map(|v| (v / n).sqrt().max(1e-6)).collect();
    let norm_rows = |rows: &[Vec<f32>]| -> Vec<Vec<f64>> {
        rows.iter()
            .map(|row| {
                (0..d)
                    .map(|j| (f64::from(row[j]) - mean[j]) / std[j])
                    .collect()
            })
            .collect()
    };
    let train_x = norm_rows(&train_z);
    let val_x = norm_rows(&val_z);
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();
    let fit = fit_ridge(&train_x, &train_y, &val_x, &val_y);
    let mut out = Vec::with_capacity(horizons.len());
    for &h in horizons {
        let (qx, qy) = collect(model, &dataset.test, h);
        let qn: Vec<Vec<f64>> = qx
            .iter()
            .map(|row| (0..d).map(|j| (row[j] - mean[j]) / std[j]).collect())
            .collect();
        out.push((h, r2_multi(&qy, &fit.predict_all(&qn))));
    }
    out
}

fn one_step_latents(model: &mut Jepa, samples: &[Sample]) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
    let mut xs = Vec::with_capacity(samples.len());
    let mut ys = Vec::with_capacity(samples.len());
    for s in samples {
        let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
        let z = model.target_latent(&y);
        xs.push(z.into_iter().map(f64::from).collect());
        ys.push(s.y_norm.clone());
    }
    (xs, ys)
}

fn jump_latents(
    model: &mut Jepa,
    jump: &mut Mlp,
    samples: &[Sample],
    h: usize,
) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
    let mut groups: BTreeMap<usize, Vec<&Sample>> = BTreeMap::new();
    for s in samples {
        groups.entry(s.group).or_default().push(s);
    }
    let mut xs = Vec::new();
    let mut ys = Vec::new();
    for group in groups.values() {
        if group.len() < h {
            continue;
        }
        for i in 0..=(group.len() - h) {
            let x: Vec<f32> = group[i].x_norm.iter().map(|&v| v as f32).collect();
            let z0 = model.encode(&x);
            let zj = jump.forward(&z0);
            xs.push(zj.into_iter().map(f64::from).collect());
            ys.push(group[i + h - 1].y_norm.clone());
        }
    }
    (xs, ys)
}

fn collect(model: &mut Jepa, samples: &[Sample], h: usize) -> (Vec<Vec<f64>>, Vec<Vec<f64>>) {
    let mut groups: BTreeMap<usize, Vec<&Sample>> = BTreeMap::new();
    for s in samples {
        groups.entry(s.group).or_default().push(s);
    }
    let mut xs = Vec::new();
    let mut ys = Vec::new();
    for group in groups.values() {
        if group.len() < h {
            continue;
        }
        for i in 0..=(group.len() - h) {
            let x: Vec<f32> = group[i].x_norm.iter().map(|&v| v as f32).collect();
            let mut z = model.encode(&x);
            for _ in 0..h {
                z = model.predict(&z);
            }
            xs.push(z.into_iter().map(f64::from).collect());
            ys.push(group[i + h - 1].y_norm.clone());
        }
    }
    (xs, ys)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::TrainConfig;
    use crate::rollout::rollout_eval;
    use crate::sim::{System, build_dataset};
    use crate::train::train_jepa;

    #[test]
    fn horizon_one_matches_rollout_eval_jepa_score() {
        let data = build_dataset(System::Oscillator);
        let cfg = TrainConfig {
            epochs: 8,
            hidden: 10,
            latent: 4,
            batch_size: 32,
            ..TrainConfig::default_for(data.dim)
        };
        let (mut model, _) = train_jepa(&data, &cfg);
        let base = rollout_eval(&mut model, &data);
        let cal = rollout_horizon_readout(&mut model, &data, &[1]);
        assert!((base.jepa[0] - cal[0].1).abs() < 1e-9);
    }
}
