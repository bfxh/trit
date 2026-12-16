//! 回归测试：Neumaier 溢出不产 NaN、大值 median/mad 不溢出、OLS 溢出不返 NaN、线性插补报错行号。

use trit_num::{NumError, impute_linear, mad, median, ols_f32, ols_f64, sum_neumaier};

#[test]
fn neumaier_overflow_and_infinity_do_not_produce_nan() {
    let overflow = sum_neumaier(&[1e308, 1e308]);
    assert!(overflow.is_infinite() && overflow.is_sign_positive());
    assert_eq!(sum_neumaier(&[f64::INFINITY]), f64::INFINITY);
    assert_eq!(sum_neumaier(&[f64::NEG_INFINITY]), f64::NEG_INFINITY);
}

#[test]
fn median_and_mad_handle_large_finite_values() {
    assert_eq!(median(&[1e308, 1e308]).unwrap(), 1e308);
    assert_eq!(mad(&[1e308, 1e308]).unwrap(), 0.0);
}

#[test]
fn ols_rejects_overflowing_targets_instead_of_returning_nan() {
    assert!(matches!(
        ols_f32(&[vec![1.0], vec![2.0]], &[1e39, 1e39], 0.0),
        Err(NumError::NonFinite { .. })
    ));
    assert!(matches!(
        ols_f64(
            &[vec![0.0], vec![1.0], vec![2.0]],
            &[1e308, 1e308, 1e308],
            0.0
        ),
        Err(NumError::NonFinite { .. })
    ));
}

#[test]
fn impute_linear_reports_original_row_index_for_non_finite_y() {
    let err = impute_linear(&[1.0, 2.0, 3.0], &[None, None, Some(f64::NAN)]).unwrap_err();
    match err {
        NumError::NonFinite { row, col, value } => {
            assert_eq!(row, 2);
            assert_eq!(col, 0);
            assert!(value.is_nan());
        }
        other => panic!("期望 NonFinite，实际 {other:?}"),
    }
}
