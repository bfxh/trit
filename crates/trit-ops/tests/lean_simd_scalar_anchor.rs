//! `trit-ops::simd::{act, scalar}` 的代码级锚点：把 `quantize_act_q8` 的
//! 对齐/有限性错误与输出长度、`row_dot_mask*` 的位顺序、`row_dot_f32/f16`
//! 的空行符号位、以及 `row_dot_q4` 的 nibble 偏移同 `SimdScalarSpec` 对拍。

use trit_ops::simd::{
    ActQuantError, quantize_act_q8, row_dot_f16, row_dot_f32, row_dot_mask, row_dot_mask2,
    row_dot_q4,
};

#[test]
fn quantize_act_q8_shape_and_errors_refine_model() {
    let (qs, ds) = quantize_act_q8(&[]).unwrap();
    assert!(qs.is_empty() && ds.is_empty());

    assert_eq!(
        quantize_act_q8(&[1.0; 31]).unwrap_err(),
        ActQuantError::NotAligned { len: 31 }
    );
    assert_eq!(
        quantize_act_q8(&[f32::NAN; 33]).unwrap_err(),
        ActQuantError::NotAligned { len: 33 }
    );

    let mut nan_block = vec![1.0f32; 32];
    nan_block[5] = f32::NAN;
    match quantize_act_q8(&nan_block).unwrap_err() {
        ActQuantError::NonFinite { index, value } => {
            assert_eq!(index, 5);
            assert!(value.is_nan());
        }
        other => panic!("期望 NonFinite，得到 {other:?}"),
    }

    let (qs, ds) = quantize_act_q8(&[1.0; 32]).unwrap();
    assert_eq!(qs.len(), 32);
    assert_eq!(ds.len(), 1);
    assert_eq!(qs, vec![127i8; 32]);
    assert_eq!(ds[0], 1.0 / 127.0);

    let mut two_blocks = vec![1.0f32; 64];
    two_blocks[32..].fill(0.0);
    let (qs, ds) = quantize_act_q8(&two_blocks).unwrap();
    assert_eq!(qs.len(), 64);
    assert_eq!(ds.len(), 2);
    assert_eq!(ds[1], 0.0);
    assert!(qs[32..].iter().all(|&q| q == 0));
    assert_eq!(qs.len(), ds.len() * 32);
}

#[test]
fn row_dot_mask_and_mask2_refine_model() {
    let empty = unsafe { row_dot_mask(&[], &[], &[]) };
    assert_eq!(empty.to_bits(), 0.0f32.to_bits());

    let ones = vec![1.0f32; 64];
    let one = unsafe { row_dot_mask(&[0b101], &[0b010], &ones) };
    assert_eq!(one, 1.0);
    assert_ne!(one, 3.0);

    let mut two_blocks = vec![1.0f32; 128];
    two_blocks[64..].fill(2.0);
    let sum = unsafe { row_dot_mask(&[1, 2], &[0, 0], &two_blocks) };
    assert_eq!(sum, 3.0);

    let mut x = vec![1.0f32; 64];
    x[1] = 2.0;
    let (a, b) = unsafe { row_dot_mask2(&[1], &[0], &[3], &[0], &x) };
    assert_eq!((a, b), (1.0, 3.0));

    let (za, zb) = unsafe { row_dot_mask2(&[], &[], &[], &[], &[]) };
    assert_eq!(za.to_bits(), 0.0f32.to_bits());
    assert_eq!(zb.to_bits(), 0.0f32.to_bits());
}

#[test]
fn row_dot_f32_f16_refine_model() {
    let empty32 = unsafe { row_dot_f32(&[], &[]) };
    assert_eq!(empty32.to_bits(), 0.0f32.to_bits());
    let empty16 = unsafe { row_dot_f16(&[], &[]) };
    assert_eq!(empty16.to_bits(), 0.0f32.to_bits());

    let dot32 = unsafe { row_dot_f32(&[1.0, 2.0, 3.0], &[4.0, 5.0, 6.0]) };
    assert_eq!(dot32, 32.0);

    // f16: 1.0 = 0x3C00, 2.0 = 0x4000, -1.0 = 0xBC00。
    let dot16 = unsafe { row_dot_f16(&[0x3C00, 0x4000, 0xBC00], &[1.5, 0.5, 2.0]) };
    assert_eq!(dot16, 0.5);

    let nan16 = unsafe { row_dot_f16(&[0x7E00], &[1.0]) };
    assert!(nan16.is_nan());
}

#[test]
fn row_dot_q4_nibble_refine_model() {
    let empty = unsafe { row_dot_q4(&[], &[], &[]) };
    assert_eq!(empty.to_bits(), 0.0f32.to_bits());

    // 每块 18 字节：f16 scale = 1.0 (0x3C00) + 16 个 nibble 字节。
    // 0x88 -> lo 0, hi 0；0x00 -> lo -8, hi -8。q 全 1 时点积为 -16。
    let mut w = vec![0x00u8, 0x3C];
    w.push(0x88);
    w.push(0x00);
    w.extend(std::iter::repeat_n(0x88u8, 14));
    assert_eq!(w.len(), 18);
    let qx = vec![1i8; 32];
    let dx = [1.0f32];
    let dot = unsafe { row_dot_q4(&w, &qx, &dx) };
    assert_eq!(dot, -16.0);
    assert_ne!(dot, 0.0);
}
