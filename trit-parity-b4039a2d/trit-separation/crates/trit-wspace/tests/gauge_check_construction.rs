//! 非栈形网络在构造期被拒绝，对应 Lean `SafeChecked` 只做局部 `Shape` 检查的边界。

use trit_wspace::{Layer, Net};

#[test]
fn non_stacked_net_is_rejected_at_construction() {
    let l0 = Layer::zeros(2, 2).unwrap();
    let tail = Layer::zeros(3, 3).unwrap();
    assert!(Net::new(vec![l0.clone(), l0, tail]).is_err());
}
