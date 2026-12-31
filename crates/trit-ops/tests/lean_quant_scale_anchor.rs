//! `trit-ops::quant::{check, scale}` 的代码级锚点：把 `inverse_scale` 的错误
//! 优先级、`scale_for` 的三条非零回退以及 `quantize` / `dequantize` 的符号与
//! 长度语义，同 `QuantScaleSpec` / `QuantScaleRefines` 对拍。

use trit_ops::quant::{QuantError, Scheme, dequantize, quantize, scale_for};
use trit_ops::trit::Trit;

#[test]
fn quant_check_refines_model() {
    for bad_scale in [
        0.0f32,
        -0.0,
        -1.0,
        f32::INFINITY,
        f32::NEG_INFINITY,
        f32::NAN,
    ] {
        assert!(
            matches!(
                quantize(&[1.0, 2.0], bad_scale),
                Err(QuantError::InvalidScale(_))
            ),
            "scale {bad_scale:?} 必须报 InvalidScale"
        );
    }

    // 非法 scale 优先于输入非有限。
    assert!(matches!(
        quantize(&[f32::NAN], 0.0),
        Err(QuantError::InvalidScale(_))
    ));

    let err = quantize(&[1.0, f32::INFINITY, f32::NAN], 1.0).unwrap_err();
    assert_eq!(
        err,
        QuantError::NonFinite {
            index: 1,
            value: f32::INFINITY,
        }
    );
    let err = quantize(&[1.0, f32::NAN, f32::INFINITY], 1.0).unwrap_err();
    match err {
        QuantError::NonFinite { index, value } => {
            assert_eq!(index, 1);
            assert!(value.is_nan());
        }
        other => panic!("期望 NonFinite，得到 {other:?}"),
    }

    assert!(quantize(&[], 1.0).unwrap().is_empty());
    let qs = quantize(&[1.0, -2.0, 0.25], 1.0).unwrap();
    assert_eq!(qs, vec![Trit::POS, Trit::NEG, Trit::ZERO]);
}

#[test]
fn quant_scale_fallbacks_refine_model() {
    for scheme in [Scheme::AbsMean, Scheme::AbsMax, Scheme::Optimal] {
        assert_eq!(scale_for(&[], scheme), 1.0, "{scheme:?} 空输入");
        assert_eq!(scale_for(&[0.0; 4], scheme), 1e-8, "{scheme:?} 全零");
        assert!(scale_for(&[0.0; 4], scheme) > 0.0);
    }

    assert_eq!(scale_for(&[1.0, -2.0], Scheme::AbsMean), 1.5);
    assert_eq!(scale_for(&[1.0, -2.0], Scheme::AbsMax), 2.0);
    assert_eq!(scale_for(&[5.0, 5.0, 5.0], Scheme::Optimal), 1e-8);
    let optimal = scale_for(&[-1.0, 1.0], Scheme::Optimal);
    assert!((optimal - 1.224).abs() < 1e-5, "optimal = {optimal}");
    assert!(optimal > 0.0);
}

#[test]
fn quantize_and_dequantize_match_sign_model() {
    for value in [-3.7f32, -0.6, 0.0, 0.6, 4.2] {
        let out = quantize(&[value], 1.0).unwrap();
        assert_eq!(out.len(), 1);
        let expected = if value > 0.0 {
            Trit::POS
        } else if value < 0.0 {
            Trit::NEG
        } else {
            Trit::ZERO
        };
        assert_eq!(out[0], expected, "value = {value}");
    }
    assert_eq!(quantize(&[0.49], 1.0).unwrap(), vec![Trit::ZERO]);

    let values = [1.0, -2.0, 0.25, 0.0];
    let qs = quantize(&values, 0.5).unwrap();
    assert_eq!(qs.len(), values.len());
    let deq = dequantize(&qs, 0.5);
    assert_eq!(deq.len(), qs.len());
    assert_eq!(deq, vec![0.5, -0.5, 0.5, 0.0]);
}
