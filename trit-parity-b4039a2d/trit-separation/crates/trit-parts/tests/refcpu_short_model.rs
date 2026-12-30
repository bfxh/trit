//! `RefCpu::forward` 对层数的下界：空模型必须返回 Err，不能进入 `layers[0]`。

use trit_parts::model::{Backend, RefCpu, TriModel};

#[test]
fn refcpu_rejects_empty_model() {
    let mut cpu = RefCpu::new(TriModel { layers: Vec::new() });
    let err = cpu.forward(&[0.0; 4 * 4 * 3], 4).unwrap_err();
    assert!(err.contains("至少 13 层"), "{err}");
}
