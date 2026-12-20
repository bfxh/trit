//! 第三十轮红队回归 R127–R130：bias_f32 在事实、任务向量、合并与移植中的语义边界。

use trit_wspace::certify::patch_facts;
use trit_wspace::{
    Edit, Error, Layer, Net, Patch, TaskVector, Trit, merge_tasks, merge_tasks_weighted,
    transplant_units,
};

fn layer_with_bias_f32(
    rows: usize,
    cols: usize,
    trits: &[i8],
    bias: &[i8],
    bias_f32: Vec<f32>,
) -> Layer {
    Layer::new(rows, cols, trits, bias)
        .expect("layer")
        .with_bias_f32(bias_f32)
        .expect("bias_f32")
}

fn bias_pair() -> (Net, Net) {
    let base = Net::new(vec![
        layer_with_bias_f32(2, 2, &[1, -1, -1, 1], &[0, -1], vec![1.5, -2.5]),
        Layer::new(1, 2, &[1, 1], &[-1]).expect("output"),
    ])
    .expect("base");
    let tuned = Net::new(vec![
        layer_with_bias_f32(2, 2, &[1, -1, -1, 1], &[1, -1], vec![1.5, -2.5]),
        Layer::new(1, 2, &[1, 1], &[-1]).expect("output"),
    ])
    .expect("tuned");
    (base, tuned)
}

#[test]
fn r127_patch_facts_noop_accounts_for_bias_f32_mutations() {
    let net = Net::new(vec![
        layer_with_bias_f32(2, 2, &[1, 1, 1, 1], &[1, 1], vec![1.5, -2.5]),
    ])
    .expect("net");
    // SwapRows 只交换了 bias_f32（三值行完全相同），仍然是实际状态变化。
    let swap = Patch::new(vec![Edit::SwapRows {
        layer: 0,
        a: 0,
        b: 1,
    }]);
    assert_eq!(patch_facts(&net, &swap).noop, 0);
    let mut applied = net.clone();
    swap.apply(&mut applied).expect("swap");
    assert_ne!(applied, net);

    // SetBias 即使目标三值偏置不变，也会整层清空 bias_f32。
    let set_bias = Patch::new(vec![Edit::SetBias {
        layer: 0,
        row: 0,
        to: Trit::Pos,
    }]);
    assert_eq!(patch_facts(&net, &set_bias).noop, 0);

    // NegateRow 对全零三值行仍会翻转 bias_f32 的符号。
    let zero = Net::new(vec![
        layer_with_bias_f32(2, 1, &[0, 0], &[0, 0], vec![3.0, -4.0]),
    ])
    .expect("zero net");
    let negate = Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }]);
    assert_eq!(patch_facts(&zero, &negate).noop, 0);
    let mut changed = zero.clone();
    negate.apply(&mut changed).expect("negate");
    assert_ne!(changed, zero);
}

#[test]
fn r128_task_vector_round_trip_restores_bias_f32_after_set_bias() {
    let (base, tuned) = bias_pair();
    let vector = TaskVector::between(&base, &tuned).expect("vector");
    let applied = vector.apply(&base).expect("apply");
    assert_eq!(applied.layers()[0].bias_f32(), &[1.5, -2.5]);
    assert_eq!(applied, tuned);
}

#[test]
fn r129_merges_preserve_bias_f32_when_vote_clears_layer_bias() {
    let (base, tuned) = bias_pair();
    let task = TaskVector::between(&base, &tuned).expect("task");
    let tasks = [task.clone(), task];
    let merged = merge_tasks(&base, &tasks).expect("merge");
    assert_eq!(merged.layers()[0].bias_f32(), &[1.5, -2.5]);
    let weighted = merge_tasks_weighted(&base, &tasks, &[1.0, 1.0]).expect("weighted merge");
    assert_eq!(weighted.layers()[0].bias_f32(), &[1.5, -2.5]);
}

#[test]
fn r130_transplant_rejects_layers_with_bias_f32() {
    let (source, dest) = bias_pair();
    let error = transplant_units(&source, &dest, 0, &[0]).expect_err("bias_f32 layer rejected");
    assert!(matches!(error, Error::Wire(message) if message.contains("f32 偏置")));
}