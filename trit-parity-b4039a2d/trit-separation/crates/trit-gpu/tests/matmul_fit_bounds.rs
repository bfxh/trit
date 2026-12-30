//! Host-side `FitBounds` contract tests: invalid shapes must fail before any
//! GPU adapter is opened or buffer is allocated.

#![cfg(feature = "gpu")]

use trit_gpu::matmul::{Inputs, MatmulShape, ShapeError, try_run};

#[test]
fn try_run_rejects_shapes_that_would_wrap_u32() {
    assert!(matches!(
        try_run(65_536, 1, 65_536),
        Err(ShapeError::IndexOverflow("m*n"))
    ));
    assert!(matches!(
        try_run(64, i32::MAX as usize, 1),
        Err(ShapeError::IndexOverflow("m*words"))
    ));
    assert!(matches!(
        try_run(1, i32::MAX as usize, 64),
        Err(ShapeError::IndexOverflow("n*words"))
    ));
    assert!(matches!(
        try_run(1, i32::MAX as usize + 1, 1),
        Err(ShapeError::KExceedsI32(_))
    ));
    assert!(matches!(
        try_run(0, 1, 1),
        Err(ShapeError::ZeroDimension("m"))
    ));
}

#[test]
fn params_are_exact_at_the_u32_edge() {
    // m*n < 2^32 and all packed indices fit u32, so this is inside Lean FitBounds.
    let shape = MatmulShape::check(65_535, 1, 65_536).unwrap();
    assert_eq!(shape.params(), [65_535, 65_536, 1]);
    assert_eq!(shape.elems, 65_535 * 65_536);
    assert_eq!(shape.macs, 65_535 * 65_536);

    let shape = MatmulShape::check(63, i32::MAX as usize, 1).unwrap();
    assert_eq!(shape.words, (i32::MAX as usize).div_ceil(32) as u32);
    assert_eq!(shape.params(), [63, 1, shape.words]);
}

#[test]
fn from_inputs_rejects_inconsistent_vectors() {
    let inp = Inputs::from_dense(2, 1, 2, &[1, -1], &[1, -1]);
    let mut tampered = inp;
    tampered.expected.pop();
    assert_eq!(
        MatmulShape::from_inputs(&tampered),
        Err(ShapeError::InputsMismatch("expected"))
    );
}

#[test]
#[should_panic(expected = "invalid matmul shape")]
fn inputs_generate_rejects_wrapping_shape_before_allocating() {
    let _ = Inputs::generate(65_536, 1, 65_536);
}
