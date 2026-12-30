#![forbid(unsafe_code)]
use trit_core::{TriVec, Ternary, TriVecError};

pub fn real_try_set(x: &mut TriVec, i: usize, v: Ternary) -> Result<(), TriVecError> {
    x.try_set(i, v)
}
