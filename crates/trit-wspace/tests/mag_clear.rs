//! `diff_exact` 的幅度门：目标为空**可达**（补一条清空编辑），非空且位模式不同才拒绝。

use trit_wspace::{Layer, Net, Patch};

fn net_with_magnitudes(bias: i8, magnitudes: &[f32]) -> Net {
    let rows = magnitudes.len();
    let layer = Layer::new(rows, 1, &vec![0i8; rows], &vec![bias; rows])
        .expect("rows x 1")
        .with_bias_f32(magnitudes.to_vec())
        .expect("有限幅度");
    Net::new(vec![layer]).expect("net")
}

fn net_without_magnitudes(bias: i8, rows: usize) -> Net {
    let layer = Layer::new(rows, 1, &vec![0i8; rows], &vec![bias; rows]).expect("rows x 1");
    Net::new(vec![layer]).expect("net")
}

fn same_bits(left: &[f32], right: &[f32]) -> bool {
    left.iter()
        .map(|x| x.to_bits())
        .eq(right.iter().map(|x| x.to_bits()))
}

fn assert_same_net(left: &Net, right: &Net) {
    for (a, b) in left.layers().iter().zip(right.layers()) {
        assert_eq!(a.trits(), b.trits(), "trits 不同");
        assert_eq!(a.bias(), b.bias(), "bias 不同");
        assert_eq!(a.is_residual(), b.is_residual(), "resid 不同");
        assert!(same_bits(a.scales(), b.scales()), "scale 位模式不同");
        assert!(same_bits(a.bias_f32(), b.bias_f32()), "bias_f32 位模式不同");
    }
}

#[test]
fn diff_exact_clears_magnitudes() {
    let from = net_with_magnitudes(1, &[1.0, 2.0]);
    let to = net_without_magnitudes(1, 2);
    assert!(
        Patch::diff(&from, &to).expect("同架构").is_empty(),
        "`diff` 看不见幅度"
    );
    let patch = Patch::diff_exact(&from, &to).expect("目标为空可达");
    assert_eq!(patch.len(), 1, "只补一条清空编辑");
    let mut net = from.clone();
    patch.apply(&mut net).expect("合法");
    assert_same_net(&net, &to);
}

#[test]
fn clearing_edit_undoes_exactly() {
    let from = net_with_magnitudes(-1, &[3.5]);
    let to = net_without_magnitudes(-1, 1);
    let patch = Patch::diff_exact(&from, &to).expect("可达");
    let mut net = from.clone();
    let journal = patch.apply(&mut net).expect("合法");
    journal.undo(&mut net);
    assert_same_net(&net, &from);
}

#[test]
fn diff_exact_keeps_bias_edit_as_the_clearing_edit() {
    let from = net_with_magnitudes(1, &[2.0]);
    let to = net_without_magnitudes(-1, 1);
    let patch = Patch::diff_exact(&from, &to).expect("改 bias 顺手清空");
    assert_eq!(patch.len(), 1, "`diff` 的 SetBias 已经清空，不再补");
    let mut net = from.clone();
    patch.apply(&mut net).expect("合法");
    assert_same_net(&net, &to);
}

#[test]
fn diff_exact_rejects_magnitudes_that_are_not_empty() {
    let from = net_with_magnitudes(1, &[1.0]);
    let to = net_with_magnitudes(1, &[2.0]);
    let error = Patch::diff_exact(&from, &to).expect_err("幅度写不回去");
    assert!(format!("{error}").contains("bias_f32"), "{error}");
}

#[test]
fn diff_exact_rejects_target_magnitudes_from_empty() {
    let from = net_without_magnitudes(1, 2);
    let to = net_with_magnitudes(1, &[1.0, 2.0]);
    assert!(
        Patch::diff_exact(&from, &to).is_err(),
        "没有编辑能写 f32 幅度"
    );
}
