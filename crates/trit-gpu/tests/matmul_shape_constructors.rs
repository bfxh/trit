//! Constructor tests shared by the host-side shape mutation entries.

#![cfg(feature = "gpu")]

use trit_gpu::matmul::Inputs;

#[test]
fn matmul_inputs_constructors_use_checked_shape() {
    let generated = Inputs::generate(2, 1, 3);
    assert_eq!(generated.words, 1);
    assert_eq!(generated.a_pos.len(), 2);
    assert_eq!(generated.b_pos.len(), 3);
    assert_eq!(generated.expected.len(), 6);

    let dense = Inputs::from_dense(2, 1, 3, &[1, -1], &[1, -1, 0]);
    assert_eq!(dense.words, 1);
    assert_eq!(dense.expected.len(), 6);
}
