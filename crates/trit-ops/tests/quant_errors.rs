//! `quantize` 拒绝非正/非有限 scale 与非有限输入（#724）。

use trit_ops::quant::{QuantError, Scheme, dequantize, quantize, quantize_with_report};
use trit_ops::trit::Trit;

#[test]
fn invalid_scale_is_rejected() {
    for scale in [0.0, -1.0, f32::NAN, f32::INFINITY] {
        assert!(matches!(
            quantize(&[0.5], scale),
            Err(QuantError::InvalidScale(_))
        ));
    }
}

#[test]
fn non_finite_values_are_rejected() {
    for value in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        assert!(matches!(
            quantize(&[value], 1.0),
            Err(QuantError::NonFinite { index: 0, .. })
        ));
    }
}

#[test]
fn finite_inputs_still_work_and_report_is_fallible() {
    assert_eq!(quantize(&[0.5, -1.5], 1.0).unwrap()[0].get(), 1);
    assert!(quantize_with_report(&[1.0, -1.0], Scheme::AbsMax).is_ok());
    assert!(quantize_with_report(&[f32::NAN], Scheme::AbsMax).is_err());
}

#[test]
fn quantize_respects_sign_and_clamps() {
    let values = [0.9f32, -0.9, 0.01, 0.0, 5.0];
    let quantized = quantize(&values, 0.5).expect("有限输入");
    assert_eq!(quantized[0].get(), 1);
    assert_eq!(quantized[1].get(), -1);
    assert_eq!(quantized[2].get(), 0);
    assert_eq!(quantized[3].get(), 0);
    assert_eq!(quantized[4].get(), 1, "超过 scale 必须截断到 +1");
}

#[test]
fn dequantize_inverts_scale() {
    let trits = [Trit::POS, Trit::NEG, Trit::ZERO];
    assert_eq!(dequantize(&trits, 0.25), vec![0.25, -0.25, 0.0]);
}
