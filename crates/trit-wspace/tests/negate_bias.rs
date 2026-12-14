//! `NegateRow` 与 `bias_f32` 的同号约束。
//!
//! Lean 侧对应 `TritFormal.WSP.NegateBias`：`Coherent`（三值偏置 = `bias_f32` 的符号）、
//! `negate_coherent`（取反保同号）、`negateTritOnly_breaks`（只翻三值会破约束）与
//! `negate_negate`（取反是对合，`Undo::NegateRow` 靠它撤销）。
//!
//! 这里用同样的数字：幅度 `3.0` / 偏置 `+1`，取反后 `-3.0` / `-1`。

use trit_wspace::edit::{Edit, Patch};
use trit_wspace::{Layer, Net, Trit};

fn net_with_bias() -> Net {
    let layer = Layer::new(1, 1, &[1], &[1])
        .expect("layer")
        .with_bias_f32(vec![3.0])
        .expect("finite bias");
    Net::new(vec![layer]).expect("net")
}

fn trit_of(value: f32) -> Trit {
    if value < 0.0 {
        Trit::Neg
    } else if value > 0.0 {
        Trit::Pos
    } else {
        Trit::Zero
    }
}

#[test]
fn negate_row_flips_bias_f32_too() {
    let mut net = net_with_bias();
    Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }])
        .apply(&mut net)
        .expect("apply");
    let layer = net.layer(0).expect("layer");
    assert_eq!(layer.bias_trit(0), Some(Trit::Neg));
    assert_eq!(layer.bias_f32(), &[-3.0]);
}

#[test]
fn negate_row_keeps_bias_sign_coherent() {
    let mut net = net_with_bias();
    Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }])
        .apply(&mut net)
        .expect("apply");
    let layer = net.layer(0).expect("layer");
    for row in 0..layer.rows() {
        if let Some(value) = layer.bias_f32().get(row) {
            assert_eq!(layer.bias_trit(row), Some(trit_of(*value)), "第 {row} 行");
        }
    }
}

#[test]
fn negate_row_twice_restores_bias_f32_bits() {
    let mut net = net_with_bias();
    let before: f32 = net.layer(0).expect("layer").bias_f32()[0];
    let journal = Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }])
        .apply(&mut net)
        .expect("apply");
    journal.undo(&mut net);
    let after = net.layer(0).expect("layer").bias_f32()[0];
    assert_eq!(before.to_bits(), after.to_bits());
}

#[test]
fn negate_row_equals_hand_built_negative_net() {
    // 取反后的网应当逐字段等于"手工按负号构造"的网（含 `bias_f32` 位模式）。
    let mut net = net_with_bias();
    Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }])
        .apply(&mut net)
        .expect("apply");
    let expected = Net::new(vec![
        Layer::new(1, 1, &[-1], &[-1])
            .expect("layer")
            .with_bias_f32(vec![-3.0])
            .expect("finite bias"),
    ])
    .expect("net");
    assert_eq!(net, expected);
}

#[test]
fn set_bias_still_clears_bias_f32() {
    let mut net = net_with_bias();
    Patch::new(vec![Edit::SetBias {
        layer: 0,
        row: 0,
        to: Trit::Pos,
    }])
    .apply(&mut net)
    .expect("apply");
    assert!(net.layer(0).expect("layer").bias_f32().is_empty());
}

#[test]
fn swap_rows_keeps_bias_f32_aligned() {
    let layer = Layer::new(2, 1, &[1, -1], &[1, -1])
        .expect("layer")
        .with_bias_f32(vec![2.0, -5.0])
        .expect("finite bias");
    let mut net = Net::new(vec![layer]).expect("net");
    Patch::new(vec![Edit::SwapRows {
        layer: 0,
        a: 0,
        b: 1,
    }])
    .apply(&mut net)
    .expect("apply");
    let layer = net.layer(0).expect("layer");
    assert_eq!(layer.bias_f32(), &[-5.0, 2.0]);
    assert_eq!(layer.bias_trit(0), Some(Trit::Neg));
}
