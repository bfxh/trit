use super::quantize;
use trit_wspace::{Layer, Net};

#[test]
fn quantize_reproduces_base_when_delta_is_zero() {
    let layer = Layer::with_scales(2, 2, &[1, 0, -1, 1], &[0, 0], vec![1.0, 1.0]).expect("layer");
    let net = Net::new(vec![layer]).expect("net");
    let (out, changed) = quantize(&net, 0, &[0.0; 2], &[0.0; 2], 2, 1);
    assert_eq!(changed, 0);
    assert_eq!(out.state_hash(), net.state_hash());
}
