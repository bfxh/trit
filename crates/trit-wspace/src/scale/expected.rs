//! `scale_task_units` 的 lambdas 长度校验：长度由单位与 dims 决定，空向量也要查。

use crate::error::{Error, Result};

use super::ScaleUnit;

fn overflow(dims: &[(usize, usize)]) -> Error {
    Error::Shape {
        what: "dims_index",
        expected: usize::MAX,
        got: dims.len(),
    }
}

pub(super) fn expected_len(unit: ScaleUnit, dims: &[(usize, usize)]) -> Option<Result<usize>> {
    match unit {
        ScaleUnit::Layer => (!dims.is_empty()).then_some(Ok(dims.len())),
        ScaleUnit::Block(0) => Some(Err(Error::InvalidBlock { block: 0 })),
        ScaleUnit::Row => Some(dims.iter().try_fold(0usize, |total, &(rows, _)| {
            total.checked_add(rows).ok_or_else(|| overflow(dims))
        })),
        ScaleUnit::Block(block) => Some(dims.iter().try_fold(0usize, |total, &(rows, cols)| {
            rows.checked_mul(cols.div_ceil(block))
                .and_then(|blocks| total.checked_add(blocks))
                .ok_or_else(|| overflow(dims))
        })),
    }
}
