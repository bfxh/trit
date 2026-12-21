//! 第二十一轮红队回归 R84–R88：算法层公开 API 的残差拓扑、重标度溢出、
//! 缩放中点溢出与 GPTQ 非有限输入校验。

use trit_wspace::gptq::{absmean, quantize, quantize_grouped, quantize_grouped_bits};
use trit_wspace::rebase::rebase;
use trit_wspace::{
    Edit, Layer, Net, Patch, TaskVector, Trit, align, dare_drop, merge_tasks, merge_tasks_weighted,
    merge_vote, transplant_units,
};

fn one_layer(trit: i8, scale: f32) -> Net {
    Net::new(vec![
        Layer::with_scales(1, 1, &[trit], &[0], vec![scale]).expect("one layer"),
    ])
    .expect("one-layer net")
}

#[test]
fn r84_align_rejects_residual_topology_mismatch() {
    let plain = one_layer(1, 1.0);
    let resid = Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("layer").residual(),
    ])
    .expect("resid net");
    assert!(
        align(&plain, &resid).is_err(),
        "align 不得接受残差拓扑不一致的网络"
    );
    assert!(
        align(&resid, &plain).is_err(),
        "反向残差拓扑不一致也必须拒绝"
    );
}

#[test]
fn r85_transplant_and_rebase_reject_residual_topology_mismatch() {
    let plain = one_layer(1, 1.0);
    let resid = Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("layer").residual(),
    ])
    .expect("resid net");
    assert!(
        transplant_units(&plain, &resid, 0, &[0]).is_err(),
        "transplant 不得跨残差拓扑搬运单元"
    );
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Neg,
    }]);
    assert!(
        rebase(&plain, &resid, &patch, false).is_err(),
        "rebase 不得把普通拓扑补丁重放到残差拓扑"
    );
    assert!(
        rebase(&resid, &plain, &patch, false).is_err(),
        "反向残差拓扑不一致也必须拒绝"
    );
}

#[test]
fn r86_dare_rejects_residual_mismatch_and_rescale_overflow() {
    let plain = one_layer(1, 1.0);
    let resid = Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("layer").residual(),
    ])
    .expect("resid net");
    assert!(
        dare_drop(&plain, &resid, 0.0, 0).is_err(),
        "DARE 不得接受残差拓扑不一致的网络"
    );
    assert!(
        dare_drop(&plain, &resid, 0.5, 0).is_err(),
        "rate>0 路径同样不得接受残差拓扑不一致的网络"
    );

    let base = one_layer(1, 1.0);
    let tuned = one_layer(-1, f32::MAX);
    assert!(
        dare_drop(&base, &tuned, 0.5, 0).is_err(),
        "重标度溢出成非有限 scale 时必须报错而不是返回不可应用补丁"
    );
}
#[test]
fn r87_merge_midpoints_do_not_overflow() {
    let left = Net::new(vec![
        Layer::with_scales(1, 1, &[1], &[0], vec![f32::MAX]).expect("left scales"),
    ])
    .expect("left net");
    let right = Net::new(vec![
        Layer::with_scales(1, 1, &[1], &[0], vec![f32::MAX]).expect("right scales"),
    ])
    .expect("right net");
    let merged = merge_vote(&left, &right).expect("等价最大 scale 的中点仍应可合并");
    assert_eq!(merged.layer(0).and_then(|layer| layer.scale(0)), Some(f32::MAX));
    let bias_left = Net::new(vec![
        Layer::new(1, 1, &[1], &[0])
            .expect("layer")
            .with_bias_f32(vec![f32::MAX])
            .expect("bias left"),
    ])
    .expect("left bias net");
    let bias_right = Net::new(vec![
        Layer::new(1, 1, &[1], &[0])
            .expect("layer")
            .with_bias_f32(vec![f32::MAX])
            .expect("bias right"),
    ])
    .expect("right bias net");
    let merged_bias = merge_vote(&bias_left, &bias_right).expect("bias 中点不得溢出");
    assert_eq!(
        merged_bias.layer(0).map(Layer::bias_f32),
        Some(&[f32::MAX][..])
    );
    let base = one_layer(1, 1.0);
    let tuned = one_layer(1, f32::MAX);
    let task_a = TaskVector::between(&base, &tuned).expect("task a");
    let task_b = TaskVector::between(&base, &tuned).expect("task b");
    let merged_tasks =
        merge_tasks(&base, &[task_a.clone(), task_b.clone()]).expect("等权中位数不得溢出");
    assert_eq!(
        merged_tasks.layer(0).and_then(|layer| layer.scale(0)),
        Some(f32::MAX)
    );
    let weighted = merge_tasks_weighted(&base, &[task_a, task_b], &[1.0, 1.0])
        .expect("加权中位数中点不得溢出");
    assert_eq!(
        weighted.layer(0).and_then(|layer| layer.scale(0)),
        Some(f32::MAX)
    );
}
#[test]
fn r88_gptq_rejects_non_finite_inputs_and_invalid_scales() {
    assert!(absmean(&[f32::NAN], 1, 1).is_err(), "NaN 权重必须拒绝");
    assert!(absmean(&[f32::INFINITY], 1, 1).is_err(), "Inf 权重必须拒绝");
    let (_, scales) = absmean(&[f32::MAX, f32::MAX], 1, 2).expect("有限大权重应可三值化");
    assert!(scales[0].is_finite() && scales[0] > 0.0);
    assert!(
        quantize(&[f32::NAN], 1, 1, &[1.0]).is_err(),
        "quantize 非有限权重必须拒绝"
    );
    assert!(
        quantize(&[1.0], 1, 1, &[f32::NAN]).is_err(),
        "quantize 非有限 Hessian 必须拒绝"
    );
    let (_, scales) =
        quantize_grouped(&[f32::MAX, f32::MAX], 1, 2, &[1.0, 0.0, 0.0, 1.0], 2)
            .expect("grouped 有限大权重应可量化");
    assert!(scales[0].is_finite() && scales[0] > 0.0);
    assert!(
        quantize_grouped_bits(&[f32::NAN], 1, 1, &[1.0], 1, 4).is_err(),
        "bits 非有限权重必须拒绝"
    );
    assert!(
        quantize_grouped_bits(&[1.0], 1, 1, &[f32::NAN], 1, 4).is_err(),
        "bits 非有限 Hessian 必须拒绝"
    );
    assert!(
        quantize_grouped_bits(&[f32::from_bits(1)], 1, 1, &[1.0], 1, 8).is_err(),
        "bits 缩放下溢成 0 scale 必须拒绝"
    );
    assert!(
        quantize_grouped(&[1.0], 1, 1, &[1.0], 1).is_ok(),
        "合法输入路径保持可用"
    );
}
