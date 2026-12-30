use super::*;

fn line_data() -> (Vec<Vec<f64>>, Vec<f64>) {
    let x: Vec<Vec<f64>> = (0..6).map(|i| vec![i as f64]).collect();
    let y: Vec<f64> = x.iter().map(|row| 2.0 * row[0] + 1.0).collect();
    (x, y)
}

#[test]
fn recovers_exact_line() {
    let (x, y) = line_data();
    let fit = ols_f64(&x, &y, 0.0).unwrap();
    assert!((fit.intercept - 1.0).abs() < 1e-12, "{}", fit.intercept);
    assert!((fit.coefficients[0] - 2.0).abs() < 1e-12);
    assert!(fit.residual_sum_squares < 1e-24);
    assert!((predict(&fit, &[10.0]) - 21.0).abs() < 1e-12);
}

#[test]
fn singular_matrix_is_an_error() {
    // 两列完全相同 ⇒ 正规方程奇异（无正则化）。
    let x = vec![
        vec![1.0, 1.0],
        vec![2.0, 2.0],
        vec![3.0, 3.0],
        vec![4.0, 4.0],
    ];
    let y = vec![1.0, 2.0, 3.0, 4.0];
    let err = ols_f64(&x, &y, 0.0).unwrap_err();
    assert!(matches!(err, NumError::Singular { .. }), "{err}");
}

#[test]
fn ridge_handles_collinear_columns() {
    let x = vec![
        vec![1.0, 1.0],
        vec![2.0, 2.0],
        vec![3.0, 3.0],
        vec![4.0, 4.0],
    ];
    let y = vec![1.0, 3.0, 4.0, 7.0];
    let fit = ols_f64(&x, &y, 0.5).unwrap();
    assert!(fit.intercept.is_finite());
    assert!(fit.coefficients.iter().all(|c| c.is_finite()));
}

#[test]
fn input_contracts_are_enforced() {
    let x = vec![vec![1.0], vec![2.0]];
    assert!(matches!(
        ols_f64(&x, &[1.0], 0.0),
        Err(NumError::LabelLength { .. })
    ));
    assert!(matches!(
        ols_f64(&x, &[1.0, f64::NAN], 0.0),
        Err(NumError::NonFinite { .. })
    ));
    assert!(matches!(
        ols_f64(&x, &[1.0, 2.0], -1.0),
        Err(NumError::BadLambda)
    ));
    assert!(matches!(
        ols_f64(&[], &[], 0.0),
        Err(NumError::NotEnoughSamples { .. })
    ));
    let ragged = vec![vec![1.0, 2.0], vec![3.0]];
    assert!(matches!(
        ols_f64(&ragged, &[1.0, 2.0], 0.0),
        Err(NumError::Dimension { .. })
    ));
}

#[test]
fn f32_reference_is_close_on_well_conditioned_data() {
    let (x, y) = line_data();
    let wide: Vec<Vec<f64>> = x.iter().map(|row| vec![row[0], row[0] * row[0]]).collect();
    let fit64 = ols_f64(&wide, &y, 0.0).unwrap();
    let beta32 = ols_f32(&wide, &y, 0.0).unwrap();
    let mut reference = vec![fit64.intercept];
    reference.extend_from_slice(&fit64.coefficients);
    for (a, b) in reference.iter().zip(&beta32) {
        let scale = a.abs().max(1.0);
        assert!(
            ((a - f64::from(*b)).abs() / scale) < 1e-5,
            "f64={a} f32={b}"
        );
    }
}

#[test]
fn results_are_bitwise_deterministic() {
    let (x, y) = line_data();
    let a = ols_f64(&x, &y, 0.0).unwrap();
    let b = ols_f64(&x, &y, 0.0).unwrap();
    assert_eq!(a.intercept.to_bits(), b.intercept.to_bits());
    assert_eq!(a.coefficients[0].to_bits(), b.coefficients[0].to_bits());
}
