//! 第三十四轮红队回归 R143–R146：RLE 绝对长度上限、稀疏缩放未命中规则不清 f32 偏置、
//! group=0 拒绝而非夹成 1、WSP1 arch 层数先于大块预留校验。

use std::collections::BTreeMap;

use trit_wspace::gptq::{quantize_grouped, quantize_grouped_bits};
use trit_wspace::residual::LowRankResidual;
use trit_wspace::{
    Error, Layer, Net, ScaleUnit, TaskVector, UnitPart, UnitPattern, from_wsp, rle_decode,
    rle_encode, scale_task_blocks_map, scale_task_blocks_patterns, scale_task_layers,
    scale_task_rows_map, scale_task_rows_patterns, scale_task_units,
};

#[test]
fn r143_rle_decode_rejects_expected_above_absolute_cap() {
    let cap = 256usize * 1024 * 1024;
    let error = rle_decode(&[], cap + 1).expect_err("声明长度超过绝对上限必须先被拒绝");
    assert!(error.to_string().contains("超过上限"), "{error}");
    assert!(rle_decode(&[], 0).expect("空流").is_empty());
    let packed = rle_encode(&[7u8; 300]);
    assert_eq!(rle_decode(&packed, 300).expect("正常往返"), vec![7u8; 300]);
}

fn bias_net(second: f32) -> Net {
    Net::new(vec![
        Layer::with_scales(2, 2, &[1, 1, 1, 1], &[0, 0], vec![1.0, 1.0])
            .expect("layer")
            .with_bias_f32(vec![0.25, second])
            .expect("bias_f32"),
    ])
    .expect("net")
}

#[allow(clippy::single_range_in_vec_init)] #[test]
fn r144_unmatched_scale_rules_preserve_bias_f32() {
    let vector = TaskVector::between(&bias_net(0.5), &bias_net(0.75)).expect("vector");
    assert_eq!(vector.bias_f32().len(), 1);

    let row_map = BTreeMap::from([((9, 9), -1.0)]);
    assert_eq!(
        scale_task_rows_map(&vector, &row_map)
            .expect("rows map")
            .bias_f32(),
        vector.bias_f32(),
        "未命中任何任务行的稀疏 map 规则不得清空 f32 偏置"
    );
    let row_pattern = UnitPattern {
        parts: vec![UnitPart::Ranges(vec![9..=9]), UnitPart::Any],
        lambda: -1.0,
    };
    assert_eq!(
        scale_task_rows_patterns(&vector, std::slice::from_ref(&row_pattern))
            .expect("rows patterns")
            .bias_f32(),
        vector.bias_f32(),
        "未匹配任何行的 pattern 不得清空 f32 偏置"
    );
    let block_map = BTreeMap::from([((9, 9, 9), 0.0)]);
    assert_eq!(
        scale_task_blocks_map(&vector, &block_map, 2)
            .expect("blocks map")
            .bias_f32(),
        vector.bias_f32(),
        "未命中任何块的稀疏 map 规则不得清空 f32 偏置"
    );
    let block_pattern = UnitPattern {
        parts: vec![UnitPart::Ranges(vec![9..=9]), UnitPart::Any, UnitPart::Any],
        lambda: -1.0,
    };
    assert_eq!(
        scale_task_blocks_patterns(&vector, std::slice::from_ref(&block_pattern), 2)
            .expect("blocks patterns")
            .bias_f32(),
        vector.bias_f32(),
        "未匹配任何块的 pattern 不得清空 f32 偏置"
    );
    assert_eq!(
        scale_task_layers(&vector, &[1.0, -1.0])
            .expect("layers")
            .bias_f32(),
        vector.bias_f32(),
        "未命中稀疏向量的层 λ<=0 不得清空 f32 偏置"
    );
    assert_eq!(
        scale_task_units(&vector, &[1.0, -1.0], &[(2, 2), (1, 1)], ScaleUnit::Layer)
            .expect("units")
            .bias_f32(),
        vector.bias_f32(),
        "未命中稀疏向量的单位 λ<=0 不得清空 f32 偏置"
    );

    let matched = BTreeMap::from([((0, 1), 0.0)]);
    assert!(
        scale_task_rows_map(&vector, &matched)
            .expect("matched rows map")
            .bias_f32()
            .is_empty(),
        "命中任务条目的 λ=0 仍须丢弃 f32 偏置"
    );
    let matched_pattern = UnitPattern {
        parts: vec![UnitPart::Ranges(vec![0..=0]), UnitPart::Ranges(vec![1..=1])],
        lambda: 0.0,
    };
    assert!(
        scale_task_rows_patterns(&vector, std::slice::from_ref(&matched_pattern))
            .expect("matched rows pattern")
            .bias_f32()
            .is_empty(),
        "命中任务条目的 pattern λ=0 仍须丢弃 f32 偏置"
    );
}

#[test]
fn r145_group_zero_is_rejected_not_clamped() {
    let weight = [1.0f32, -2.0, 3.0, 0.5];
    let hessian = [
        1.0f32, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0,
    ];
    let error = quantize_grouped(&weight, 1, 4, &hessian, 0).expect_err("GPTQ group=0");
    assert!(matches!(error, Error::InvalidBlock { block: 0 }), "{error}");
    let error = quantize_grouped_bits(&weight, 1, 4, &hessian, 0, 2).expect_err("bits group=0");
    assert!(matches!(error, Error::InvalidBlock { block: 0 }), "{error}");
    let trits = [1i8, -1, 1, 0];
    let error = LowRankResidual::build(&weight, 1, 4, &trits, &[1.0; 4], 0, 1)
        .expect_err("残差 group=0");
    assert!(matches!(error, Error::InvalidBlock { block: 0 }), "{error}");

    let (_, scales) = quantize_grouped(&weight, 1, 4, &hessian, 9).expect("group>cols 仍夹到 cols");
    assert_eq!(scales.len(), 1);
    assert!(
        LowRankResidual::build(&weight, 1, 4, &trits, &[1.0], 9, 1)
            .expect("残差 group>cols")
            .is_some()
    );
}

#[test]
fn r146_arch_layer_count_must_fit_following_lines() {
    let mut text = String::from("wsp1\narch");
    for _ in 0..1000 {
        text.push_str(" 1");
    }
    text.push('\n');
    let error = from_wsp(&text).expect_err("声明 999 层却没有层记录");
    assert!(matches!(error, Error::Parse { .. }), "{error}");
    assert!(error.to_string().contains("arch 声明"), "{error}");
    assert!(error.to_string().contains("实际只有 0 行"), "{error}");
}