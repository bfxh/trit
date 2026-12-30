#![forbid(unsafe_code)]
use trit_core::TriVec;

pub fn real_from_binary(ones: Vec<u64>, len: usize) -> TriVec {
    TriVec::from_binary(ones, len)
}
