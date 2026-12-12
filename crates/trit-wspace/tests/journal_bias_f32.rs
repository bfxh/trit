//! `SetBias` 的 f32 负载：改三值偏置会清空 `bias_f32`，撤销必须把它一起还原。
use trit_wspace::{Edit, Layer, Net, Patch, Trit};

#[test]
fn undo_restores_bias_f32_after_set_bias() {
    let head = Layer::new(2, 2, &[1, -1, 0, 1], &[1, -1])
        .unwrap()
        .with_bias_f32(vec![0.25, -0.75])
        .unwrap();
    let tail = Layer::new(2, 2, &[1, 0, -1, 1], &[0, 1]).unwrap();
    let mut net = Net::new(vec![head, tail]).unwrap();
    let before = net.layers().to_vec();
    let journal = Patch::new(vec![Edit::SetBias {
        layer: 0,
        row: 0,
        to: Trit::Neg,
    }])
    .apply(&mut net)
    .unwrap();
    assert!(net.layers()[0].bias_f32().is_empty());
    journal.undo(&mut net);
    assert_eq!(net.layers(), before.as_slice());
}
