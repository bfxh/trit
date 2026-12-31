use super::quantize;
use trit_wspace::{Layer, Net};

#[test]
fn quantize_reproduces_base_when_delta_is_zero() {
    let layer = Layer::with_scales(
        4,
        4,
        &[1, 0, -1, 1, 0, 1, 1, -1, -1, 0, 1, 0, 1, -1, 0, 1],
        &[0, 0, 0, 0],
        vec![1.0; 4],
    )
    .expect("layer");
    let net = Net::new(vec![layer]).expect("net");
    let (out, changed, per_block) = quantize(&net, 0, &[0.0; 4], &[0.0; 4], 4, 2, 1);
    assert_eq!(changed, 0);
    assert_eq!(per_block, vec![0, 0]);
    assert_eq!(out.state_hash(), net.state_hash());
}
