//! 第二十二轮红队回归 R89–R93：gauge 对齐的带符号零与残差耦合校验、
//! 局部化残差输入重构、readout 调权架构校验与空行记录校验。

use trit_wspace::plan::{align_gauge, verify_row_checks};
use trit_wspace::{
    Edit, Layer, LocalizeSelection, Net, Oracle, TaskVector, Trit, TuneMerge, TuneMetric,
    localize_row, tune_task_weights_metric,
};

fn two_layer_plain() -> (Net, Net) {
    let hidden = Layer::with_scales(2, 2, &[1, 0, 0, -1], &[0, 1], vec![1.0, 2.0])
        .expect("hidden")
        .with_bias_f32(vec![0.0, 0.0])
        .expect("bias_f32");
    let out = Layer::with_scales(1, 2, &[1, 0], &[0], vec![1.0]).expect("out");
    let from = Net::new(vec![hidden, out]).expect("from");
    let hidden_to = Layer::with_scales(2, 2, &[0, -1, 1, 0], &[1, 0], vec![2.0, 1.0])
        .expect("hidden_to")
        .with_bias_f32(vec![0.0, 0.0])
        .expect("bias_to");
    let out_to = Layer::with_scales(1, 2, &[0, 1], &[0], vec![1.0]).expect("out_to");
    let to = Net::new(vec![hidden_to, out_to]).expect("to");
    (from, to)
}

#[test]
fn r89_gauge_alignment_accepts_signed_zero_bias_flip() {
    let hidden = Layer::with_scales(1, 1, &[1], &[0], vec![1.0])
        .expect("hidden")
        .with_bias_f32(vec![0.0])
        .expect("bias f32");
    let out = Layer::with_scales(1, 1, &[1], &[0], vec![1.0]).expect("out");
    let from = Net::new(vec![hidden, out]).expect("from");
    let hidden_to = Layer::with_scales(1, 1, &[-1], &[0], vec![1.0])
        .expect("hidden_to")
        .with_bias_f32(vec![0.0])
        .expect("bias_to");
    let out_to = Layer::with_scales(1, 1, &[-1], &[0], vec![1.0]).expect("out_to");
    let to = Net::new(vec![hidden_to, out_to]).expect("to");
    let found = align_gauge(&from, &to)
        .expect("align_gauge")
        .expect("翻转带符号零偏置的合法对齐不应被误判为不存在");
    assert!(found.layers()[0].flip()[0]);
    assert!(found.verify(&from, &to).expect("verify"));
}

#[test]
fn r90_gauge_alignment_apply_rejects_residual_coupling_mismatch() {
    let (from, to) = two_layer_plain();
    let found = align_gauge(&from, &to)
        .expect("align_gauge")
        .expect("plain alignment");
    assert_eq!(found.apply(&from).expect("apply plain"), to);

    let residual = Net::new(vec![
        Layer::with_scales(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0])
            .expect("residual")
            .residual(),
        Layer::with_scales(1, 2, &[1, 1], &[0], vec![1.0]).expect("residual out"),
    ])
    .expect("residual net");
    assert!(
        found.apply(&residual).is_err(),
        "非残差对齐不得把非恒等隐藏置换作用到残差层上"
    );
}

#[test]
fn r91_localize_row_uses_residual_layer_input() {
    let hidden = Layer::with_scales(2, 2, &[0, 0, 1, 0], &[0, 0], vec![1.0, 1.0])
        .expect("residual hidden")
        .residual();
    let out = Layer::with_scales(1, 2, &[1, 1], &[0], vec![1.0]).expect("out");
    let net = Net::new(vec![hidden, out]).expect("net");
    let oracle = Oracle::new(
        vec![vec![Trit::Pos, Trit::Pos]],
        vec![vec![Trit::Pos]],
    )
    .expect("oracle");
    let localized = localize_row(&net, &oracle, 1, 0, 0, 1).expect("localize_row");
    assert!(localized.sampled);
    assert_eq!(localized.selection, LocalizeSelection::Adaptive);
    assert_eq!(localized.probed, 1);
    assert!(
        localized.top.iter().all(|impact| matches!(
            impact.edit,
            Edit::SetTrit {
                layer: 1,
                row: 0,
                col: 0,
                ..
            }
        )),
        "残差跳连后的第 0 列处于活跃态，抽样应选中它: {:?}",
        localized.top
    );
}

#[test]
fn r92_tune_readout_rejects_output_shape_mismatch() {
    let base = Net::new(vec![Layer::new(1, 1, &[1], &[0]).expect("base")]).expect("net");
    let task = TaskVector::between(&base, &base).expect("task");
    let oracle = Oracle::new(
        vec![vec![Trit::Pos]],
        vec![vec![Trit::Pos, Trit::Neg]],
    )
    .expect("oracle");
    assert!(
        tune_task_weights_metric(
            &base,
            std::slice::from_ref(&task),
            &oracle,
            0,
            TuneMetric::Readout,
            &[1.0],
            TuneMerge::Plain,
        )
        .is_err(),
        "Readout 指标必须像其他指标一样检查输出维度"
    );
    assert!(
        tune_task_weights_metric(
            &base,
            std::slice::from_ref(&task),
            &oracle,
            0,
            TuneMetric::Exact,
            &[1.0],
            TuneMerge::Plain,
        )
        .is_err()
    );
}

#[test]
fn r93_verify_row_checks_validates_empty_checks_and_shapes() {
    let layer = Layer::new(1, 2, &[1, 0], &[0]).expect("layer");
    assert!(verify_row_checks(&layer, 9, &[Trit::Pos, Trit::Zero], Trit::Zero, &[]).is_err());
    assert!(verify_row_checks(&layer, 0, &[Trit::Pos], Trit::Zero, &[]).is_err());
    assert!(verify_row_checks(&layer, 0, &[Trit::Pos, Trit::Zero], Trit::Zero, &[])
        .expect("合法空记录"));
}