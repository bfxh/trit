//! Q8 激活量化拒绝非对齐长度与非有限值（#725）。

use trit_ops::simd::{ActQuantError, quantize_act_q8};

#[test]
fn unaligned_length_is_rejected() {
    for len in [1, 31, 33, 65] {
        assert!(matches!(
            quantize_act_q8(&vec![0.0; len]),
            Err(ActQuantError::NotAligned { len: actual }) if actual == len
        ));
    }
}

#[test]
fn non_finite_blocks_are_rejected() {
    for value in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        let mut values = vec![0.0; 32];
        values[7] = value;
        assert!(matches!(
            quantize_act_q8(&values),
            Err(ActQuantError::NonFinite { index: 7, .. })
        ));
    }
}

#[test]
fn aligned_finite_input_still_quantizes() {
    let mut values = vec![0.0; 32];
    values[0] = 1.0;
    values[1] = -1.0;
    let (quantized, scales) = quantize_act_q8(&values).expect("合法激活");
    assert_eq!((quantized.len(), scales.len()), (32, 1));
}

#[test]
fn empty_input_is_valid() {
    let (quantized, scales) = quantize_act_q8(&[]).expect("空输入");
    assert!(quantized.is_empty() && scales.is_empty());
}
