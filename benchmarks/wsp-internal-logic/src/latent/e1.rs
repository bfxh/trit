//! E1：参数潜空间。合成 4×16 QAT 小层，以及可选的真实 MiniLM 单层复算。

use trit_train::layer::TernaryLinear;
use trit_train::quant::{Ste, quantize_with_scale};
use trit_wspace::residual::LowRankResidual;
use trit_wspace::safetensors::read_tensor;

use super::util::{dot_f32, dot_f64, mse, pearson, quantile, uniform};

/// 用 Gram-Schmidt 生成 `cols` 个 `rows` 维正交列（两遍正交化），作为随机方向对照的基。
fn orthonormal_columns(rows: usize, cols: usize, seed: &mut u64) -> Vec<Vec<f64>> {
    let mut out: Vec<Vec<f64>> = Vec::with_capacity(cols);
    while out.len() < cols {
        let mut v: Vec<f64> = (0..rows).map(|_| uniform(seed)).collect();
        for _ in 0..2 {
            for q in &out {
                let proj = dot_f64(&v, q);
                for (vi, qi) in v.iter_mut().zip(q) {
                    *vi -= proj * qi;
                }
            }
        }
        let norm = dot_f64(&v, &v).sqrt();
        if norm > 1e-12 {
            out.push(v.into_iter().map(|x| x / norm).collect());
        }
    }
    out
}

/// 合成 4×16 QAT 线性层：训练 latent、boundary margin、残差 SVD 与随机方向对照。
pub fn synthetic() {
    const ROWS: usize = 4;
    const COLS: usize = 16;
    const TRAIN: usize = 96;
    const TEST: usize = 96;

    let mut data_seed = 0x51A7_u64;
    let mut x_train = Vec::with_capacity(TRAIN);
    for _ in 0..TRAIN {
        x_train.push(
            (0..COLS)
                .map(|_| uniform(&mut data_seed) as f32)
                .collect::<Vec<_>>(),
        );
    }
    let true_w: Vec<Vec<f64>> = (0..ROWS)
        .map(|r| {
            (0..COLS)
                .map(|c| {
                    ((r as f64 + 1.0) * (c as f64 + 1.0) * 0.37).sin() + 0.25 * ((r + c) % 3) as f64
                        - 0.25
                })
                .collect()
        })
        .collect();
    let target_of = |x: &[f32], noise: f64| -> Vec<f64> {
        let xf: Vec<f64> = x.iter().map(|v| f64::from(*v)).collect();
        (0..ROWS)
            .map(|r| dot_f64(&true_w[r], &xf) + noise)
            .collect()
    };
    let y_train: Vec<Vec<f64>> = x_train
        .iter()
        .map(|x| target_of(x, 0.03 * uniform(&mut data_seed)))
        .collect();

    let mut init_seed = 0xE1EE_u64;
    let mut layer = TernaryLinear::new(
        ROWS,
        COLS,
        |r, c| (0.9 * true_w[r][c] + 0.01 * uniform(&mut init_seed)) as f32,
        Ste::Identity,
        0.0005,
        0.06,
    );
    for _ in 0..25 {
        for (x, y) in x_train.iter().zip(&y_train) {
            let target: Vec<f32> = y.iter().map(|v| *v as f32).collect();
            layer.train_step(x, &target);
        }
    }

    let latent = layer.latent().to_vec();
    let scales = layer.scales().to_vec();
    let mut q_flat = Vec::with_capacity(ROWS * COLS);
    let mut qtrit: Vec<Vec<i8>> = Vec::with_capacity(ROWS);
    for r in 0..ROWS {
        let q = quantize_with_scale(&latent[r * COLS..(r + 1) * COLS], scales[r]);
        q_flat.extend_from_slice(&q);
        qtrit.push(q);
    }

    let mut x_test = Vec::with_capacity(TEST);
    for _ in 0..TEST {
        x_test.push(
            (0..COLS)
                .map(|_| uniform(&mut data_seed) as f32)
                .collect::<Vec<_>>(),
        );
    }
    let y_test: Vec<Vec<f64>> = x_test.iter().map(|x| target_of(x, 0.0)).collect();

    // f32 latent 前向、三值前向、残差能量。
    let mut f32_preds = Vec::with_capacity(TEST);
    let mut tri_preds = Vec::with_capacity(TEST);
    for x in &x_test {
        let mut p32 = Vec::with_capacity(ROWS);
        let mut ptr = Vec::with_capacity(ROWS);
        for r in 0..ROWS {
            let row = &latent[r * COLS..(r + 1) * COLS];
            p32.push(dot_f32(row, x));
            let qrow: Vec<f32> = qtrit[r].iter().map(|v| f32::from(*v)).collect();
            ptr.push(f64::from(scales[r]) * dot_f32(&qrow, x));
        }
        f32_preds.push(p32);
        tri_preds.push(ptr);
    }
    let loss_f32 = mse(
        &f32_preds.iter().flatten().copied().collect::<Vec<_>>(),
        &y_test.iter().flatten().copied().collect::<Vec<_>>(),
    );
    let loss_tri = mse(
        &tri_preds.iter().flatten().copied().collect::<Vec<_>>(),
        &y_test.iter().flatten().copied().collect::<Vec<_>>(),
    );
    let (mut res_sq, mut w_sq) = (0.0f64, 0.0f64);
    for r in 0..ROWS {
        for c in 0..COLS {
            let w = f64::from(latent[r * COLS + c]);
            let approx = f64::from(scales[r]) * f64::from(qtrit[r][c]);
            res_sq += (w - approx).powi(2);
            w_sq += w * w;
        }
    }
    let rho = if w_sq > 0.0 {
        (res_sq / w_sq).sqrt()
    } else {
        0.0
    };

    // Boundary margin 与相邻 trit 翻转的 MSE 变化。
    let mut margins = Vec::with_capacity(ROWS * COLS);
    let mut flip_loss_delta = Vec::with_capacity(ROWS * COLS);
    for r in 0..ROWS {
        for c in 0..COLS {
            let w = f64::from(latent[r * COLS + c]);
            let s = f64::from(scales[r]).max(f64::MIN_POSITIVE);
            let q = i32::from(qtrit[r][c]);
            let z = w / s;
            let margin = 0.5 - (z - f64::from(q)).abs();
            margins.push(margin);
            let flipped = match q {
                1 => 0,
                -1 => 0,
                _ => {
                    if w >= 0.0 {
                        1
                    } else {
                        -1
                    }
                }
            };
            let mut preds = Vec::with_capacity(TEST);
            for x in &x_test {
                let mut p = Vec::with_capacity(ROWS);
                for rr in 0..ROWS {
                    let mut acc = 0.0f64;
                    for cc in 0..COLS {
                        let qi = if rr == r && cc == c {
                            f64::from(flipped)
                        } else {
                            f64::from(qtrit[rr][cc])
                        };
                        acc += qi * f64::from(x[cc]);
                    }
                    p.push(f64::from(scales[rr]) * acc);
                }
                preds.extend(p);
            }
            let flat_y: Vec<f64> = y_test.iter().flatten().copied().collect();
            let loss_flip = mse(&preds, &flat_y);
            flip_loss_delta.push((loss_flip - loss_tri).abs());
        }
    }
    let mut sorted_m = margins.clone();
    sorted_m.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let corr = pearson(&margins, &flip_loss_delta);

    // 低秩残差侧车：rank 扫描（0/1/2/4/8），用现有 LowRankResidual；
    // 同 rank、同 Frobenius 范数的随机方向残差作为对照（16 个固定种子）。
    let flat_y: Vec<f64> = y_test.iter().flatten().copied().collect();
    let x_test_f: Vec<Vec<f64>> = x_test
        .iter()
        .map(|x| x.iter().map(|v| f64::from(*v)).collect())
        .collect();
    let mut rank_lines = Vec::new();
    for rank in [0usize, 1, 2, 4, 8] {
        let sidecar = if rank == 0 {
            None
        } else {
            LowRankResidual::build(&latent, ROWS, COLS, &q_flat, &scales, COLS, rank)
                .expect("合法小层残差")
        };
        let mut preds = Vec::with_capacity(TEST * ROWS);
        for x in &x_test {
            for r in 0..ROWS {
                let qrow: Vec<f32> = qtrit[r].iter().map(|v| f32::from(*v)).collect();
                let mut y = f64::from(scales[r]) * dot_f32(&qrow, x);
                if let Some(s) = &sidecar {
                    y += s.correction_direct(r, x);
                }
                preds.push(y);
            }
        }
        let loss = mse(&preds, &flat_y);
        let params = sidecar.as_ref().map_or(0, LowRankResidual::params);
        let mut line = format!("rank={rank} mse={loss:.5} sidecar_params={params}");
        if let Some(s) = &sidecar {
            let mut corr_mat = vec![vec![0.0f64; COLS]; ROWS];
            for r in 0..ROWS {
                for c in 0..COLS {
                    let mut unit = vec![0.0f32; COLS];
                    unit[c] = 1.0;
                    corr_mat[r][c] = s.correction_direct(r, &unit);
                }
            }
            let fro = corr_mat.iter().flatten().map(|v| v * v).sum::<f64>().sqrt();
            let effective_rank = s.rank().max(1);
            let mut rand_losses = Vec::new();
            for trial in 0..16usize {
                let mut rseed = 0xE1C0_u64 + (rank as u64) * 991 + trial as u64 * 17;
                let u_cols = orthonormal_columns(ROWS, effective_rank, &mut rseed);
                let v_cols = orthonormal_columns(COLS, effective_rank, &mut rseed);
                let scale = fro / (effective_rank as f64).sqrt();
                let mat: Vec<Vec<f64>> = (0..ROWS)
                    .map(|r| {
                        (0..COLS)
                            .map(|c| {
                                scale
                                    * (0..effective_rank)
                                        .map(|k| u_cols[k][r] * v_cols[k][c])
                                        .sum::<f64>()
                            })
                            .collect()
                    })
                    .collect();
                let mut rpreds = Vec::with_capacity(TEST * ROWS);
                for (ti, x) in x_test_f.iter().enumerate() {
                    for r in 0..ROWS {
                        rpreds.push(tri_preds[ti][r] + dot_f64(&mat[r], x));
                    }
                }
                rand_losses.push(mse(&rpreds, &flat_y));
            }
            let mean = rand_losses.iter().sum::<f64>() / rand_losses.len() as f64;
            let min = rand_losses.iter().copied().fold(f64::INFINITY, f64::min);
            let max = rand_losses
                .iter()
                .copied()
                .fold(f64::NEG_INFINITY, f64::max);
            line.push_str(&format!(
                " random_mse={mean:.5} random_range=[{min:.5},{max:.5}]"
            ));
        }
        rank_lines.push(line);
    }

    println!("E1 参数潜空间（4x16 QAT 线性层，seed 固定，train={TRAIN} test={TEST}）");
    println!("  f32_latent_mse={loss_f32:.5} ternary_mse={loss_tri:.5} residual_rho={rho:.4}");
    println!(
        "  margin: p10={:.4} p50={:.4} p90={:.4} | pearson(margin, |delta_mse|)={corr:.3}",
        quantile(&sorted_m, 0.10),
        quantile(&sorted_m, 0.50),
        quantile(&sorted_m, 0.90)
    );
    for line in rank_lines {
        println!("  {line}");
    }
}

struct LayerProbe {
    r: Vec<Vec<f64>>,
    x: Vec<Vec<f32>>,
    mse0: f64,
}

fn probe_residual(
    weights: &[f32],
    trits: &[i8],
    scales: &[f32],
    rows: usize,
    cols: usize,
) -> LayerProbe {
    const PROBES: usize = 64;
    let mut seed = 0xE1A7_2026u64;
    let scale = 1.0 / (cols as f64).sqrt();
    let x: Vec<Vec<f32>> = (0..PROBES)
        .map(|_| {
            (0..cols)
                .map(|_| (uniform(&mut seed) * scale) as f32)
                .collect()
        })
        .collect();
    let mut r = vec![vec![0.0f64; PROBES]; rows];
    let mut sq = 0.0f64;
    for (p, xp) in x.iter().enumerate() {
        for row in 0..rows {
            let base = row * cols;
            let mut acc32 = 0.0f64;
            let mut accq = 0.0f64;
            for col in 0..cols {
                let xv = f64::from(xp[col]);
                acc32 += f64::from(weights[base + col]) * xv;
                accq += f64::from(trits[base + col]) * xv;
            }
            let residual = acc32 - f64::from(scales[row]) * accq;
            r[row][p] = residual;
            sq += residual * residual;
        }
    }
    LayerProbe {
        r,
        x,
        mse0: sq / (rows * PROBES) as f64,
    }
}

fn random_probe_mse(
    rows: usize,
    cols: usize,
    probes: &LayerProbe,
    fro: f64,
    rank: usize,
    trials: usize,
) -> (f64, f64, f64) {
    let mut losses = Vec::with_capacity(trials);
    for trial in 0..trials {
        let mut seed = 0xE1B0_u64 + rank as u64 * 997 + trial as u64 * 31;
        let u_cols = orthonormal_columns(rows, rank, &mut seed);
        let v_cols = orthonormal_columns(cols, rank, &mut seed);
        let scale = fro / (rank as f64).sqrt();
        let nprobes = probes.x.len();
        let mut sq = 0.0f64;
        for (p, xp) in probes.x.iter().enumerate() {
            let xf: Vec<f64> = xp.iter().map(|v| f64::from(*v)).collect();
            let proj: Vec<f64> = (0..rank).map(|k| dot_f64(&v_cols[k], &xf)).collect();
            for row in 0..rows {
                let pred = scale * (0..rank).map(|k| u_cols[k][row] * proj[k]).sum::<f64>();
                let diff = pred - probes.r[row][p];
                sq += diff * diff;
            }
        }
        losses.push(sq / (rows * nprobes) as f64);
    }
    let mean = losses.iter().sum::<f64>() / losses.len().max(1) as f64;
    let min = losses.iter().copied().fold(f64::INFINITY, f64::min);
    let max = losses.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    (mean, min, max)
}

/// 真实 MiniLM 6 层 `query.weight`：行 absmean 三值化、残差谱与随机方向对照、
/// margin 与单 trit 翻转的 probe MSE 相关性。
pub fn real(path: &str) {
    const RANKS: [usize; 3] = [4, 16, 64];
    const MAX_RANK: usize = 64;
    let mut rhos = Vec::new();
    let mut corrs = Vec::new();
    let mut energies_16 = Vec::new();
    let mut energies_64 = Vec::new();
    println!("E1 real MiniLM: row-absmean ternary + LowRankResidual (6 layers query.weight)");
    for layer_idx in 0..6usize {
        let name = format!("encoder.layer.{layer_idx}.attention.self.query.weight");
        let weights = read_tensor(path, &name).expect("MiniLM query tensor");
        let (rows, cols) = (weights.rows, weights.cols);
        let layer = weights.to_layer().expect("ternary layer");
        let trits: Vec<i8> = layer.trits().iter().map(|t| t.to_i8()).collect();
        let scales: Vec<f32> = (0..rows)
            .map(|r| layer.scale(r).expect("row scale"))
            .collect();
        let mut res_sq = 0.0f64;
        let mut w_sq = 0.0f64;
        for (idx, &w) in weights.values.iter().enumerate() {
            let row = idx / cols;
            let approx = f64::from(scales[row]) * f64::from(trits[idx]);
            let w = f64::from(w);
            res_sq += (w - approx).powi(2);
            w_sq += w * w;
        }
        let rho = (res_sq / w_sq).sqrt();
        let fro = res_sq.sqrt();

        let probes = probe_residual(&weights.values, &trits, &scales, rows, cols);
        let mut sidecar =
            LowRankResidual::build(&weights.values, rows, cols, &trits, &scales, cols, MAX_RANK)
                .expect("real layer sidecar")
                .expect("nonzero rank");

        let mut margins = Vec::with_capacity(rows * cols);
        let mut delta_losses = Vec::with_capacity(rows * cols);
        for row in 0..rows {
            let s = f64::from(scales[row]).max(f64::MIN_POSITIVE);
            for col in 0..cols {
                let w = f64::from(weights.values[row * cols + col]);
                let q = i32::from(trits[row * cols + col]);
                margins.push(0.5 - (w / s - f64::from(q)).abs());
                let flipped = match q {
                    1 | -1 => 0,
                    _ => {
                        if w >= 0.0 {
                            1
                        } else {
                            -1
                        }
                    }
                };
                let delta = s * f64::from(flipped - q);
                let mut change = 0.0f64;
                for (p, xp) in probes.x.iter().enumerate() {
                    let before = probes.r[row][p];
                    let after = before + delta * f64::from(xp[col]);
                    change += after * after - before * before;
                }
                delta_losses.push((change / (rows * probes.x.len()) as f64).abs());
            }
        }
        let mut sorted_m = margins.clone();
        sorted_m.sort_by(|a, b| a.partial_cmp(b).unwrap());
        let corr = pearson(&margins, &delta_losses);
        println!(
            "  layer={layer_idx} tensor={name} shape={rows}x{cols} rho={rho:.4} margin(p10={:.4},p50={:.4},p90={:.4}) pearson(margin,|delta_mse|)={corr:.3}",
            quantile(&sorted_m, 0.10),
            quantile(&sorted_m, 0.50),
            quantile(&sorted_m, 0.90)
        );
        let mut line0 = format!(
            "    rank=0 probe_mse={:.6} energy=0.000 sidecar_params=0",
            probes.mse0
        );
        println!("{line0}");
        let mut energy_by_rank = Vec::new();
        for &rank in &RANKS {
            sidecar.set_rank(rank).expect("shrink sidecar");
            let mut sq = 0.0f64;
            for (p, xp) in probes.x.iter().enumerate() {
                let proj = sidecar.projections(xp);
                for row in 0..rows {
                    let pred = sidecar.correction(row, &proj);
                    let diff = pred - probes.r[row][p];
                    sq += diff * diff;
                }
            }
            let loss = sq / (rows * probes.x.len()) as f64;
            let energy = 1.0 - loss / probes.mse0.max(f64::MIN_POSITIVE);
            let (rmean, rmin, rmax) = random_probe_mse(rows, cols, &probes, fro, rank, 4);
            line0 = format!(
                "    rank={rank} probe_mse={loss:.6} energy={energy:.3} sidecar_params={} random_mse={rmean:.6} random_range=[{rmin:.6},{rmax:.6}]",
                sidecar.params()
            );
            println!("{line0}");
            energy_by_rank.push((rank, energy));
        }
        rhos.push(rho);
        corrs.push(corr);
        energies_16.push(
            energy_by_rank
                .iter()
                .find(|(r, _)| *r == 16)
                .map_or(0.0, |(_, e)| *e),
        );
        energies_64.push(
            energy_by_rank
                .iter()
                .find(|(r, _)| *r == 64)
                .map_or(0.0, |(_, e)| *e),
        );
    }
    let mean = |v: &[f64]| v.iter().sum::<f64>() / v.len().max(1) as f64;
    println!(
        "  summary layers=6 rho_mean={:.4} pearson_mean={:.3} energy16_mean={:.3} energy64_mean={:.3}",
        mean(&rhos),
        mean(&corrs),
        mean(&energies_16),
        mean(&energies_64)
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn orthonormal_columns_are_orthogonal() {
        let mut seed = 7;
        let cols = orthonormal_columns(6, 3, &mut seed);
        for i in 0..3 {
            for j in 0..3 {
                let d = dot_f64(&cols[i], &cols[j]);
                assert!((d - if i == j { 1.0 } else { 0.0 }).abs() < 1e-9);
            }
        }
    }
}
