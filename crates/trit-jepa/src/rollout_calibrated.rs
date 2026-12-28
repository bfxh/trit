//! 逐 horizon 读出的诊断：对每个 H 用该 H 的 train/val rollout latent 单独拟合
//! 岭读出，衡量“滚出来的 latent 里是否还保留可线性解码的未来状态”。
//!
//! 注意：这不是 `rollout_eval` 的默认口径（默认固定使用一步 readout），
//! 而是用来区分“潜空间本身坏了”与“一步 readout 不适配滚出来的 latent”。

use crate::eval::{fit_ridge, r2_multi};
use crate::model::Jepa;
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
            let mut z = model.encoder.forward(&x);
            for _ in 0..h {
                z = model.predictor.forward(&z);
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
