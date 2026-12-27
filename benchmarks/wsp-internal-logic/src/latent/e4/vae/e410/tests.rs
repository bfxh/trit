use super::*;

fn matrix_rank(mut rows: Vec<Vec<f64>>) -> usize {
    let cols = rows.first().map_or(0, Vec::len);
    let mut rank = 0usize;
    for col in 0..cols {
        let Some(pivot) = (rank..rows.len()).find(|&i| rows[i][col].abs() > 1e-9) else {
            continue;
        };
        rows.swap(rank, pivot);
        let pv = rows[rank][col];
        for i in (rank + 1)..rows.len() {
            let factor = rows[i][col] / pv;
            if factor.abs() > 1e-12 {
                for j in col..cols {
                    rows[i][j] -= factor * rows[rank][j];
                }
            }
        }
        rank += 1;
        if rank == rows.len() {
            break;
        }
    }
    rank
}

fn feature_rows(fold: usize, features: Features) -> Vec<Vec<f64>> {
    train_conditions(fold)
        .iter()
        .map(|&c| {
            let mut row = vec![1.0f64];
            row.extend(
                feature_vec(&condition(c), features)
                    .into_iter()
                    .map(f64::from),
            );
            row
        })
        .collect()
}

#[test]
fn quadratic_features_include_cross_terms() {
    let c = condition(3);
    let f = feature_vec(&c, Features::Quadratic);
    assert_eq!(f.len(), BITS + 6);
    assert_eq!(&f[..BITS], &c[..]);
    for (idx, (i, j)) in QUAD_PAIRS.iter().enumerate() {
        assert!((f[BITS + idx] - c[*i] * c[*j]).abs() < 1e-6);
    }
}

#[test]
fn cycle_features_span_triangular_xor_target_for_mode_zero() {
    let cfg = Config {
        name: "test",
        task: Task::Quadratic,
        features: Features::Cycle,
        residual: 0,
        prior: PriorKind::Zero,
        denoise: 0.0,
        bits_aux: 0.0,
    };
    let mut model = Model::new(cfg, 9);
    model.mode_w.fill(0.0);
    assert_eq!(model.fd, BITS + 4);
    let stride = model.fd + 1;
    // 特征顺序：c0..c3, c0c1, c1c2, c2c3, c3c0。
    model.mode_w[1 + 4] = -1.0;
    model.mode_w[stride + 1 + 5] = -1.0;
    model.mode_w[2 * stride + 1 + 6] = -1.0;
    model.mode_w[3 * stride + 1 + 3] = 1.0;
    for out in 4..OUTPUTS {
        model.mode_w[out * stride] = -1.0;
    }
    for c_idx in 0..16 {
        let c = condition(c_idx);
        let y = target_for(Task::Quadratic, c_idx, 0);
        let logits = model.decode_logits(&c, 0, &[]);
        for (l, t) in logits.iter().zip(&y) {
            assert!((l - t).abs() < 1e-5, "c={c_idx} l={l} t={t}");
        }
    }
}

#[test]
fn quadratic_head_spans_triangular_xor_target_for_mode_zero() {
    let cfg = Config {
        name: "test",
        task: Task::Quadratic,
        features: Features::Quadratic,
        residual: 0,
        prior: PriorKind::Zero,
        denoise: 0.0,
        bits_aux: 0.0,
    };
    let mut model = Model::new(cfg, 7);
    model.mode_w.fill(0.0);
    let stride = model.fd + 1;
    // out0=-c0c1, out1=-c1c2, out2=-c2c3, out3=c3; 后 3 位为 mode 0 签名 -1。
    model.mode_w[1 + 4] = -1.0;
    model.mode_w[stride + 1 + 7] = -1.0;
    model.mode_w[2 * stride + 1 + 9] = -1.0;
    model.mode_w[3 * stride + 1 + 3] = 1.0;
    for out in 4..OUTPUTS {
        model.mode_w[out * stride] = -1.0;
    }
    for c_idx in 0..16 {
        let c = condition(c_idx);
        let y = target_for(Task::Quadratic, c_idx, 0);
        let logits = model.decode_logits(&c, 0, &[]);
        assert!(exact_logits(&logits, &y), "c={c_idx}");
        for (l, t) in logits.iter().zip(&y) {
            assert!((l - t).abs() < 1e-5, "c={c_idx} l={l} t={t}");
        }
    }
}

#[test]
fn quadratic_target_is_bijective_within_each_mode() {
    for m in 0..MODES {
        let codes: std::collections::HashSet<usize> = (0..16)
            .map(|c| {
                let y = target_for(Task::Quadratic, c, m);
                let mut code = 0usize;
                for (k, v) in y.iter().enumerate() {
                    if *v > 0.0 {
                        code |= 1 << k;
                    }
                }
                code
            })
            .collect();
        assert_eq!(codes.len(), 16, "mode={m}");
    }
}

#[test]
fn quadratic_features_rank_10_but_cycle_features_rank_9_on_folds() {
    for fold in 0..FOLDS.len() {
        assert_eq!(matrix_rank(feature_rows(fold, Features::Quadratic)), 10);
        assert_eq!(matrix_rank(feature_rows(fold, Features::Cycle)), 9);
    }
}
