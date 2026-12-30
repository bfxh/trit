#![forbid(unsafe_code)]
use trit_core::{TriVec, Algebra};
use trit_core::bulk::ShapeError;

pub fn real_and_assign(x: &mut TriVec, other: &TriVec, alg: Algebra) -> Result<(), ShapeError> {
    x.and_assign(other, alg)
}

pub fn real_or_assign(x: &mut TriVec, other: &TriVec, alg: Algebra) -> Result<(), ShapeError> {
    x.or_assign(other, alg)
}
