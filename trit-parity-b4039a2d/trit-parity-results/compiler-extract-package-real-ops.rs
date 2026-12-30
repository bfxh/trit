#![forbid(unsafe_code)]
use trit_core::TriVec;

pub fn real_len(x: &TriVec) -> usize {
    x.len()
}

pub fn real_is_empty(x: &TriVec) -> bool {
    x.is_empty()
}

pub fn real_words(x: &TriVec) -> usize {
    x.words()
}
