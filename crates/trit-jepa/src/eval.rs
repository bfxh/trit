//! JEPA 审计：R1–R12 风格的基线、双币种、方差分解与物理量探针。
//!
//! - 基线：mean / persist / linear-extrap / ridge oracle（同输入线性最优，λ 在 val 选）；
//! - 币种一：latent cosine（尺度不变）；
//! - 币种二：state R²（把预测 latent 用 train-fit 岭读出到归一化状态，scale-sensitive）；
//! - 方差分解：`R² = C_between + C_within`，`w_between = SST_between/SST`；
//! - 线性探针：从在线编码器 latent 读物理量。

use crate::model::Jepa;
use crate::sim::{Dataset, Sample, System};
use trit_num::{Fit, ols_f64, predict};

/// 在样本上做一次 score 用的预测（顺序与 samples 一致）。
pub type Preds = Vec<Vec<f64>>;

/// 方法得分。
#[derive(Clone, Debug)]
pub struct MethodScore {
    /// 方法名。
    pub name: String,
    /// 总体 R²（归一化状态空间，全部维度合并）。
    pub r2: f64,
    /// 方差分解。
    pub anova: Anova,
}

/// `R² = C_between + C_within` 的精确分解结果。
#[derive(Clone, Debug)]
pub struct Anova {
    /// 总体 R²。
    pub r2: f64,
    /// between 方差占比 `SST_between/SST`（“只猜轨迹均值”的恒等上限）。
    pub w_between: f64,
    /// between 部分的 R²。
    pub r2_between: f64,
    /// within 部分的 R²（真正预测轨迹内变化）。
    pub r2_within: f64,
    /// between 对总 R² 的贡献。
    pub c_between: f64,
    /// within 对总 R² 的贡献。
    pub c_within: f64,
    /// `SST_between`。
    pub sst_between: f64,
    /// `SST_within`。
    pub sst_within: f64,
    /// `SSE_between`。
    pub sse_between: f64,
    /// `SSE_within`。
    pub sse_within: f64,
}

/// 物理量线性探针结果。
#[derive(Clone, Debug)]
pub struct ProbeScore {
    /// 物理量名。
    pub names: Vec<&'static str>,
    /// 每个物理量的 test R²。
    pub r2: Vec<f64>,
    /// 平均 test R²。
    pub mean_r2: f64,
    /// 最大绝对误差（物理单位）。
    pub max_abs_err: f64,
    /// 使用的岭 λ。
    pub lambda: f64,
}

/// 完整审计报告。
#[derive(Clone, Debug)]
pub struct AuditReport {
    /// train latent cosine（预测 vs EMA 目标）。
    pub train_cos: f64,
    /// test latent cosine。
    pub test_cos: f64,
    /// 各方法 state R² / 方差分解（含 JEPA）。
    pub methods: Vec<MethodScore>,
    /// 在线编码器 latent 读物理量。
    pub probe: ProbeScore,
    /// 探针在 test 上的物理量预测（trit-symbolic 修复审计用）。
    pub probe_pred: Preds,
    /// train / val / test 样本数。
    pub sizes: (usize, usize, usize),
}

/// 多层岭回归（每个输出维各一个 `Fit`，λ 在 val 上按总 MSE 选）。
#[derive(Clone, Debug)]
pub struct Ridge {
    /// 每个输出维的拟合。
    pub fits: Vec<Fit>,
    /// 选中的 λ。
    pub lambda: f64,
}

impl Ridge {
    /// 预测一行。
    #[must_use]
    pub fn predict(&self, row: &[f64]) -> Vec<f64> {
        self.fits.iter().map(|fit| predict(fit, row)).collect()
    }

    /// 批量预测。
    #[must_use]
    pub fn predict_all(&self, x: &[Vec<f64>]) -> Preds {
        x.iter().map(|row| self.predict(row)).collect()
    }
}

/// 在 `(x,y)` 上拟合、在 `(xv,yv)` 上选 λ 的岭回归。
pub fn fit_ridge(x: &[Vec<f64>], y: &[Vec<f64>], xv: &[Vec<f64>], yv: &[Vec<f64>]) -> Ridge {
    let lambda_grid = [1e-6, 1e-4, 1e-3, 1e-2, 1e-1, 1.0, 10.0, 100.0];
    let out_dim = y.first().map_or(0, Vec::len);
    let mut best: Option<Ridge> = None;
    for &lambda in &lambda_grid {
        let mut fits = Vec::with_capacity(out_dim);
        let mut ok = true;
        for d in 0..out_dim {
            let col: Vec<f64> = y.iter().map(|row| row[d]).collect();
            match ols_f64(x, &col, lambda) {
                Ok(fit) => fits.push(fit),
                Err(_) => {
                    ok = false;
                    break;
                }
            }
        }
        if !ok {
            continue;
        }
        let cand = Ridge { fits, lambda };
        let mse = mean_sq_error(&cand.predict_all(xv), yv);
        if best
            .as_ref()
            .is_none_or(|b| mse < mean_sq_error(&b.predict_all(xv), yv))
        {
            best = Some(cand);
        }
    }
    best.expect("λ 网格全部失败（至少 100.0 应可解）")
}

fn mean_sq_error(pred: &[Vec<f64>], y: &[Vec<f64>]) -> f64 {
    let mut s = 0.0;
    let mut n = 0usize;
    for (p, t) in pred.iter().zip(y) {
        for (a, b) in p.iter().zip(t) {
            let d = a - b;
            s += d * d;
            n += 1;
        }
    }
    s / n.max(1) as f64
}

/// 标量 R²。
#[must_use]
pub fn r2(y: &[f64], pred: &[f64]) -> f64 {
    let mean = y.iter().sum::<f64>() / y.len().max(1) as f64;
    let sst: f64 = y.iter().map(|&v| (v - mean).powi(2)).sum();
    let sse: f64 = y.iter().zip(pred).map(|(&a, &b)| (a - b).powi(2)).sum();
    if sst <= 1e-15 { 0.0 } else { 1.0 - sse / sst }
}

/// 多样本多维度合并 R²（逐维不同尺度已在归一化空间里）。
#[must_use]
pub fn r2_multi(y: &[Vec<f64>], pred: &[Vec<f64>]) -> f64 {
    let dims = y.first().map_or(0, Vec::len);
    let n = y.len().max(1) as f64;
    let mut means = vec![0.0; dims];
    for row in y {
        for d in 0..dims {
            means[d] += row[d];
        }
    }
    for m in &mut means {
        *m /= n;
    }
    let mut sst = 0.0;
    let mut sse = 0.0;
    for (row, p) in y.iter().zip(pred) {
        for d in 0..dims {
            sst += (row[d] - means[d]).powi(2);
            sse += (row[d] - p[d]).powi(2);
        }
    }
    if sst <= 1e-15 { 0.0 } else { 1.0 - sse / sst }
}

/// ANOVA 方差分解（按 `Sample.group` 分组，在 `y_norm` 上）。
#[must_use]
pub fn anova(samples: &[Sample], pred: &[Vec<f64>]) -> Anova {
    let dims = samples.first().map_or(0, |s| s.y_norm.len());
    let n = samples.len();
    let nf = n.max(1) as f64;
    let mut global = vec![0.0; dims];
    for s in samples {
        for d in 0..dims {
            global[d] += s.y_norm[d];
        }
    }
    for g in &mut global {
        *g /= nf;
    }
    let mut groups: std::collections::BTreeMap<usize, Vec<usize>> =
        std::collections::BTreeMap::new();
    for (i, s) in samples.iter().enumerate() {
        groups.entry(s.group).or_default().push(i);
    }
    let mut sst_between = 0.0;
    let mut sst_within = 0.0;
    let mut sse_between = 0.0;
    let mut sse_within = 0.0;
    for idxs in groups.values() {
        let ng = idxs.len() as f64;
        let mut tmean = vec![0.0; dims];
        let mut pmean = vec![0.0; dims];
        for &i in idxs {
            for d in 0..dims {
                tmean[d] += samples[i].y_norm[d];
                pmean[d] += pred[i][d];
            }
        }
        for d in 0..dims {
            tmean[d] /= ng;
            pmean[d] /= ng;
            sst_between += ng * (tmean[d] - global[d]).powi(2);
            sse_between += ng * (pmean[d] - tmean[d]).powi(2);
        }
        for &i in idxs {
            for d in 0..dims {
                sst_within += (samples[i].y_norm[d] - tmean[d]).powi(2);
                let centered_t = samples[i].y_norm[d] - tmean[d];
                let centered_p = pred[i][d] - pmean[d];
                sse_within += (centered_t - centered_p).powi(2);
            }
        }
    }
    let sst = sst_between + sst_within;
    let sse = sse_between + sse_within;
    let r2v = if sst > 1e-15 { 1.0 - sse / sst } else { 0.0 };
    let w_between = if sst > 1e-15 { sst_between / sst } else { 0.0 };
    let r2_between = if sst_between > 1e-15 {
        1.0 - sse_between / sst_between
    } else {
        0.0
    };
    let r2_within = if sst_within > 1e-15 {
        1.0 - sse_within / sst_within
    } else {
        0.0
    };
    Anova {
        r2: r2v,
        w_between,
        r2_between,
        r2_within,
        c_between: w_between * r2_between,
        c_within: (1.0 - w_between) * r2_within,
        sst_between,
        sst_within,
        sse_between,
        sse_within,
    }
}

/// 运行完整审计（会在 test 上评估，但不参与训练/拟合）。
#[must_use]
pub fn audit(model: &mut Jepa, dataset: &Dataset) -> AuditReport {
    let train_x: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.x_norm.clone()).collect();
    let train_y: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.y_norm.clone()).collect();
    let val_x: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.x_norm.clone()).collect();
    let val_y: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.y_norm.clone()).collect();
    let test_x: Vec<Vec<f64>> = dataset.test.iter().map(|s| s.x_norm.clone()).collect();
    let test_y: Vec<Vec<f64>> = dataset.test.iter().map(|s| s.y_norm.clone()).collect();
    let dim = dataset.dim;

    // JEPA 预测 latent 及 latent cosine。
    let train_zhat = predicted_latents(model, &dataset.train);
    let val_zhat = predicted_latents(model, &dataset.val);
    let test_zhat = predicted_latents(model, &dataset.test);
    let train_cos = mean_latent_cos(model, &dataset.train);
    let test_cos = mean_latent_cos(model, &dataset.test);
    let jepa_readout = fit_ridge(&train_zhat, &train_y, &val_zhat, &val_y);
    let jepa_test_pred = jepa_readout.predict_all(&test_zhat);

    // baselines
    let train_mean: Vec<f64> = (0..dim)
        .map(|d| {
            dataset.train.iter().map(|s| s.y_norm[d]).sum::<f64>() / dataset.train.len() as f64
        })
        .collect();
    let mean_pred = vec![train_mean; dataset.test.len()];
    let persist_pred: Preds = dataset.test.iter().map(|s| s.x_norm.clone()).collect();
    let extrap_pred: Preds = dataset
        .test
        .iter()
        .map(|s| {
            (0..dim)
                .map(|d| 2.0 * s.x_norm[d] - s.prev_norm[d])
                .collect()
        })
        .collect();
    let ridge = fit_ridge(&train_x, &train_y, &val_x, &val_y);
    let ridge_pred = ridge.predict_all(&test_x);

    let mut methods = Vec::new();
    for (name, pred) in [
        ("mean", &mean_pred),
        ("persist", &persist_pred),
        ("linear-extrap", &extrap_pred),
        ("ridge-oracle", &ridge_pred),
        ("jepa-readout", &jepa_test_pred),
    ] {
        methods.push(MethodScore {
            name: name.to_string(),
            r2: r2_multi(&test_y, pred),
            anova: anova(&dataset.test, pred),
        });
    }

    // 物理量探针：从 encoder latent（非预测）读原始物理量。
    let train_z = encoded_latents(model, &dataset.train);
    let val_z = encoded_latents(model, &dataset.val);
    let test_z = encoded_latents(model, &dataset.test);
    let names: Vec<&'static str> = match dataset.system {
        System::Sir => vec!["S", "I", "R"],
        System::Oscillator => vec!["x", "y"],
        System::Lorenz => vec!["x", "y", "z"],
    };
    let train_phys: Vec<Vec<f64>> = dataset.train.iter().map(|s| s.x.clone()).collect();
    let val_phys: Vec<Vec<f64>> = dataset.val.iter().map(|s| s.x.clone()).collect();
    let test_phys: Vec<Vec<f64>> = dataset.test.iter().map(|s| s.x.clone()).collect();
    let probe_model = fit_ridge(&train_z, &train_phys, &val_z, &val_phys);
    let probe_pred = probe_model.predict_all(&test_z);
    let mut r2s = Vec::new();
    let mut max_abs = 0.0f64;
    for d in 0..dim {
        let truth: Vec<f64> = test_phys.iter().map(|r| r[d]).collect();
        let pred: Vec<f64> = probe_pred.iter().map(|r| r[d]).collect();
        r2s.push(r2(&truth, &pred));
        for (a, b) in truth.iter().zip(&pred) {
            max_abs = max_abs.max((a - b).abs());
        }
    }
    let mean_r2 = r2s.iter().sum::<f64>() / r2s.len().max(1) as f64;
    AuditReport {
        train_cos,
        test_cos,
        methods,
        probe: ProbeScore {
            names,
            r2: r2s,
            mean_r2,
            max_abs_err: max_abs,
            lambda: probe_model.lambda,
        },
        probe_pred: probe_pred.clone(),
        sizes: (dataset.train.len(), dataset.val.len(), dataset.test.len()),
    }
}

fn encoded_latents(model: &mut Jepa, samples: &[Sample]) -> Vec<Vec<f64>> {
    samples
        .iter()
        .map(|s| {
            let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
            model
                .encoder
                .forward(&x)
                .into_iter()
                .map(f64::from)
                .collect()
        })
        .collect()
}

fn predicted_latents(model: &mut Jepa, samples: &[Sample]) -> Vec<Vec<f64>> {
    samples
        .iter()
        .map(|s| {
            let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
            let z = model.encoder.forward(&x);
            model
                .predictor
                .forward(&z)
                .into_iter()
                .map(f64::from)
                .collect()
        })
        .collect()
}

fn mean_latent_cos(model: &mut Jepa, samples: &[Sample]) -> f64 {
    let mut sum = 0.0;
    for s in samples {
        let x: Vec<f32> = s.x_norm.iter().map(|&v| v as f32).collect();
        let y: Vec<f32> = s.y_norm.iter().map(|&v| v as f32).collect();
        sum += f64::from(model.latent_cos(&x, &y));
    }
    sum / samples.len().max(1) as f64
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::sim::{System, build_dataset};

    #[test]
    fn anova_identity_holds_for_random_predictions() {
        let data = build_dataset(System::Sir);
        let test = &data.test;
        let pred: Vec<Vec<f64>> = test
            .iter()
            .map(|s| s.y_norm.iter().map(|v| v + 0.3).collect())
            .collect();
        let a = anova(test, &pred);
        let sse = a.sse_between + a.sse_within;
        let direct: f64 = test
            .iter()
            .zip(&pred)
            .map(|(s, p)| {
                s.y_norm
                    .iter()
                    .zip(p)
                    .map(|(t, q)| (t - q).powi(2))
                    .sum::<f64>()
            })
            .sum();
        assert!((sse - direct).abs() < 1e-9, "sse {sse} direct {direct}");
        assert!((a.c_between + a.c_within - a.r2).abs() < 1e-9);
    }

    #[test]
    fn r2_multi_perfect_is_one_and_constant_is_zero() {
        let y = vec![vec![1.0, 2.0], vec![3.0, 4.0], vec![5.0, 6.0]];
        assert!((r2_multi(&y, &y) - 1.0).abs() < 1e-12);
        let mean = vec![vec![3.0, 4.0]; 3];
        let c = r2_multi(&y, &mean);
        assert!(c.abs() < 1e-12, "constant predictor R²={c}");
    }

    #[test]
    fn ridge_readout_fits_linear_data() {
        let x: Vec<Vec<f64>> = (0..20).map(|i| vec![i as f64, (i * i) as f64]).collect();
        let y: Vec<Vec<f64>> = x
            .iter()
            .map(|r| vec![2.0 * r[0] - 0.5 * r[1] + 1.0])
            .collect();
        let model = fit_ridge(&x[..15], &y[..15], &x[15..], &y[15..]);
        let pred = model.predict_all(&x[15..]);
        for (p, t) in pred.iter().zip(&y[15..]) {
            assert!((p[0] - t[0]).abs() < 1e-6);
        }
    }
}
