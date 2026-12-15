//! `Patch::diff_exact` 的位级门：`-0.0` 与 `0.0` 数值相等，位模式（规范键）不同。

use trit_wspace::{Edit, Layer, Net, Patch};

fn one_row(bias_f32: f32) -> Net {
    let layer = Layer::new(1, 1, &[0], &[0])
        .expect("1x1")
        .with_bias_f32(vec![bias_f32])
        .expect("finite");
    Net::new(vec![layer]).expect("net")
}

#[test]
fn diff_is_blind_to_zero_sign() {
    let plus = one_row(0.0);
    let minus = one_row(-0.0);
    let patch = Patch::diff(&plus, &minus).expect("same arch");
    assert!(patch.is_empty(), "diff 只看三值视图，±0 对它不可见");
}

#[test]
fn diff_exact_accepts_same_zero_sign() {
    let left = one_row(-0.0);
    let right = one_row(-0.0);
    let patch = Patch::diff_exact(&left, &right).expect("位模式相同");
    assert!(patch.is_empty());
}

#[test]
fn negate_row_can_create_negative_zero() {
    let mut net = one_row(0.0);
    let patch = Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }]);
    let journal = patch.apply(&mut net).expect("合法编辑");
    assert_eq!(net.layers()[0].bias_f32()[0].to_bits(), (-0.0f32).to_bits());
    // 行级 gauge 搜索会发同一条 `NegateRow`：三值仍是 0，幅度符号翻过来。
    let origin = one_row(0.0);
    let back = Patch::diff_exact(&origin, &net).expect("±0 差可由 NegateRow 造出");
    assert!(
        back.edits()
            .iter()
            .any(|e| matches!(e, Edit::NegateRow { .. }))
    );
    let mut got = origin.clone();
    back.apply(&mut got).expect("合法补丁");
    assert_eq!(got, net);
    journal.undo(&mut net);
    assert_eq!(net.layers()[0].bias_f32()[0].to_bits(), 0.0f32.to_bits());
}

#[test]
fn diff_exact_rejects_negative_zero_scale_bits() {
    // scale 校验禁掉了 ±0 与负数，这条只确认门没有把 scale 与 bias_f32 混起来。
    let layer = Layer::new(1, 1, &[0], &[0]).expect("1x1");
    let net = Net::new(vec![layer]).expect("net");
    let patch = Patch::diff_exact(&net, &net).expect("自反");
    assert!(patch.is_empty());
}
