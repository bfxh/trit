#![forbid(unsafe_code)]
use trit_core::{TriVec, Ternary, TriVecError};

pub fn real_try_get(x: &TriVec, i: usize) -> Result<Ternary, TriVecError> {
    x.try_get(i)
}
