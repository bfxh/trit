//! `Patch::diff` 的盲区与 `Patch::diff_exact` 的拒绝条件。
//!
//! Lean 侧对应 `TritFormal.WSP.DiffExact`：任何编辑序列都把 `bias_f32` 变成“原值”或“空”，
//! 所以目标幅度既不是原值也不空时，不存在能到达的逐点补丁。

use trit_wspace::edit::{Edit, Patch};
use trit_wspace::{Layer, Net, Trit};

fn base_layer(scale: f32, bias_f32: Option<Vec<f32>>) -> Layer {
    let layer = Layer::new(1, 1, &[1], &[1]).expect("layer");
    let layer = match bias_f32 {
        Some(values) => layer.with_bias_f32(values).expect("finite bias"),
        None => layer,
    };
    Net::new(vec![layer])
        .and_then(|mut net| {
            Patch::new(vec![Edit::SetScale {
                layer: 0,
                row: 0,
                to: scale,
            }])
            .apply(&mut net)?;
            Ok(net)
        })
        .expect("net")
        .layer(0)
        .expect("layer")
        .clone()
}

fn net_of(layer: Layer) -> Net {
    Net::new(vec![layer]).expect("net")
}

fn changed(from: &Net, edits: Vec<Edit>) -> Net {
    let mut net = from.clone();
    Patch::new(edits).apply(&mut net).expect("apply");
    net
}

#[test]
fn diff_is_blind_to_bias_f32() {
    let from = net_of(base_layer(1.0, Some(vec![3.0])));
    let to = net_of(base_layer(1.0, Some(vec![-3.0])));
    let patch = Patch::diff(&from, &to).expect("diff");
    assert!(patch.is_empty(), "三值视图相同 ⇒ 空补丁");
    let mut actual = from.clone();
    patch.apply(&mut actual).expect("apply");
    assert_ne!(actual, to, "空补丁到不了只差 bias_f32 的目标");
}

#[test]
fn diff_exact_rejects_bias_f32_only_difference() {
    let from = net_of(base_layer(1.0, Some(vec![3.0])));
    let to = net_of(base_layer(1.0, Some(vec![-3.0])));
    let err = Patch::diff_exact(&from, &to).expect_err("应当拒绝");
    assert!(format!("{err}").contains("bias_f32"), "{err}");
}

#[test]
fn diff_exact_survives_trit_edit_on_f32_layer() {
    // `SetTrit` 不动 `bias_f32`：三值差异与幅度差异互不干扰时可以精确到达。
    let from = net_of(base_layer(1.0, Some(vec![3.0])));
    let to = changed(
        &from,
        vec![Edit::SetTrit {
            layer: 0,
            row: 0,
            col: 0,
            to: Trit::Neg,
        }],
    );
    let patch = Patch::diff_exact(&from, &to).expect("diff_exact");
    assert_eq!(patch.edits().len(), 1);
    let mut actual = from.clone();
    patch.apply(&mut actual).expect("apply");
    assert_eq!(actual, to);
}

#[test]
fn diff_exact_rejects_bias_edit_when_f32_present() {
    // 三值偏置改掉、幅度留在 3.0：`SetBias` 会清空幅度，补丁到不了目标。
    let from = net_of(base_layer(1.0, Some(vec![3.0])));
    let to = changed(
        &from,
        vec![Edit::SetBias {
            layer: 0,
            row: 0,
            to: Trit::Neg,
        }],
    );
    let plain = Patch::diff(&from, &to).expect("diff");
    assert!(!plain.is_empty(), "三值偏置不同 ⇒ 非空补丁");
    let err = Patch::diff_exact(&from, &to).expect_err("应当拒绝");
    assert!(format!("{err}").contains("bias"), "{err}");
}

#[test]
fn diff_exact_is_exact_without_f32() {
    let from = net_of(base_layer(1.0, None));
    let to = changed(
        &from,
        vec![
            Edit::SetTrit {
                layer: 0,
                row: 0,
                col: 0,
                to: Trit::Neg,
            },
            Edit::SetScale {
                layer: 0,
                row: 0,
                to: 0.5,
            },
        ],
    );
    let patch = Patch::diff_exact(&from, &to).expect("diff_exact");
    let mut actual = from.clone();
    patch.apply(&mut actual).expect("apply");
    assert_eq!(actual, to);
}

#[test]
fn diff_exact_rejects_residual_mismatch() {
    let from = net_of(base_layer(1.0, None));
    let to = net_of(base_layer(1.0, None).residual());
    let err = Patch::diff_exact(&from, &to).expect_err("应当拒绝");
    assert!(format!("{err}").contains("resid"), "{err}");
}
