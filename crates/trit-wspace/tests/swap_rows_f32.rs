//! `SwapRows` 的 f32 负载：`bias_f32` / `scales` 也按同一对行号交换，撤销后整层还原。
use trit_wspace::{Edit, Layer, Net, Patch};

#[test]
fn swap_rows_swaps_f32_payload_and_undo_restores() {
    let head = Layer::with_scales(2, 2, &[1, -1, 0, 1], &[1, -1], vec![1.5, 2.5])
        .unwrap()
        .with_bias_f32(vec![0.25, -0.75])
        .unwrap();
    let tail = Layer::new(2, 2, &[1, 0, -1, 1], &[0, 1]).unwrap();
    let mut net = Net::new(vec![head, tail]).unwrap();
    let before = net.layers().to_vec();
    let journal = Patch::new(vec![Edit::SwapRows {
        layer: 0,
        a: 0,
        b: 1,
    }])
    .apply(&mut net)
    .unwrap();
    assert_eq!(net.layers()[0].scales(), &[2.5, 1.5]);
    assert_eq!(net.layers()[0].bias_f32(), &[-0.75, 0.25]);
    journal.undo(&mut net);
    assert_eq!(net.layers(), before.as_slice());
}
