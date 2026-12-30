#![forbid(unsafe_code)]
use trit_core::{TriVec, TriVecError};

pub fn real_try_from_binary(ones: Vec<u64>, len: usize) -> Result<TriVec, TriVecError> {
    TriVec::try_from_binary(ones, len)
}
