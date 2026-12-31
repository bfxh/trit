//! `trit-ops::bench` 的代码级锚点：把 `to_f16` 的位域截断、`pack_q4` 的
//! 全零块打包、`ternary_weights` 的固定种子输出、以及 `measure_rounds` 的
//! 7 内核轮转同 `BenchSpec` / `BenchRefines` 模型对拍。

use trit_ops::Trit;
use trit_ops::bench::{measure_rounds, pack_q4, ternary_weights, to_f16};

#[test]
fn bench_f16_pack_and_weights_refine_model() {
    assert_eq!(to_f16(f32::from_bits(0x0000_0000)), 0x0000);
    assert_eq!(to_f16(-0.0), 0x8000);
    assert_eq!(to_f16(1.0), 0x3C00);
    assert_eq!(to_f16(-1.0), 0xBC00);
    assert_eq!(to_f16(f32::from_bits(0x477F_E000)), 0x7BFF);
    assert_eq!(to_f16(65_536.0), 0x7C00);
    assert_eq!(to_f16(-65_536.0), 0xFC00);
    assert_eq!(to_f16(f32::from_bits(0x3800_0000)), 0x0000);
    assert_eq!(to_f16(f32::from_bits(0x387F_E000)), 0x0000);
    assert_eq!(to_f16(f32::from_bits(0x3880_0000)), 0x0400);
    assert_eq!(to_f16(f32::from_bits(0x3F80_1FFF)), 0x3C00);
    assert_ne!(to_f16(65_536.0), 0x7BFF);

    let zero_block = pack_q4(&[0.0f32; 32]);
    assert_eq!(zero_block.len(), 18);
    assert_eq!(&zero_block[..2], &[0, 0]);
    assert!(zero_block[2..].iter().all(|&b| b == 0x88));
    assert_eq!(pack_q4(&[0.0f32; 31]).len(), 0);
    assert_eq!(pack_q4(&[0.0f32; 33]).len(), 18);
    assert_ne!(pack_q4(&[0.0f32; 33]).len(), 36);

    let weights = ternary_weights(1, 3, 0);
    assert_eq!(weights.len(), 1);
    assert_eq!(weights[0].len(), 3);
    assert_eq!(
        weights[0].iter().map(|t| t.get()).collect::<Vec<_>>(),
        vec![-1, 1, -1]
    );
    let two_rows = ternary_weights(2, 7, 0);
    assert_eq!(two_rows.len(), 2);
    assert_eq!(two_rows[0].len(), 7);
    assert_eq!(two_rows[1].len(), 7);
    assert_eq!(two_rows[1][0], Trit::NEG);
}

#[test]
fn bench_rounds_and_kernel_set_refine_model() {
    let mut callbacks = 0usize;
    let results = measure_rounds(1, 32, 1, 0, |_round, ms| {
        callbacks += 1;
        assert_eq!(ms.len(), 7);
    });
    assert_eq!(callbacks, 1, "rounds = 0 必须被夹到 1");
    assert_eq!(results.len(), 7);
    let names: Vec<&str> = results.iter().map(|m| m.name.as_str()).collect();
    assert_eq!(
        names,
        vec![
            "f32  (4 B)",
            "f16  (2 B)",
            "Q4_0 (0.5 B)",
            "trit 双导轨标量 (0.25 B)",
            "trit 双导轨掩码 (0.25 B)",
            "trit tryte 查表 (0.2 B)",
            "trit 自动选核",
        ]
    );
    let bpp: Vec<f64> = results.iter().map(|m| m.bytes_per_weight).collect();
    assert_eq!(bpp, vec![4.0, 2.0, 0.5, 0.25, 0.25, 0.2, 0.25]);
    assert!(results.iter().all(|m| m.ns > 0.0 && m.gmac_s.is_finite()));
    assert!(
        results
            .iter()
            .all(|m| m.max_err.is_finite() && m.max_err < 1.0)
    );
}
