//! `ScaleUnit` 扁平索引的 checked 映射（从 `scale.rs` 拆出）。

use crate::error::{Error, Result};

use super::ScaleUnit;

fn overflow(dims: &[(usize, usize)]) -> Error {
    Error::Shape {
        what: "dims_index",
        expected: usize::MAX,
        got: dims.len(),
    }
}

/// `unit_lambdas` 越界错误；`expected` 用饱和加避免 `index == usize::MAX` 时溢出。
pub(super) fn need_lambda(index: usize, got: usize) -> Error {
    Error::Shape {
        what: "unit_lambdas",
        expected: index.saturating_add(1),
        got,
    }
}

pub(super) fn index_of(
    unit: ScaleUnit,
    dims: &[(usize, usize)],
    layer: usize,
    row: usize,
    col: usize,
) -> Result<usize> {
    match unit {
        ScaleUnit::Layer => Ok(layer),
        ScaleUnit::Block(0) => Err(Error::InvalidBlock { block: 0 }),
        ScaleUnit::Row => {
            let mut offset = 0usize;
            for &(rows, _) in dims.iter().take(layer) {
                offset = offset.checked_add(rows).ok_or_else(|| overflow(dims))?;
            }
            if dims.get(layer).is_none() {
                return Err(Error::Shape {
                    what: "row_lambdas",
                    expected: layer.saturating_add(1),
                    got: dims.len(),
                });
            }
            offset.checked_add(row).ok_or_else(|| overflow(dims))
        }
        ScaleUnit::Block(block) => {
            let mut offset = 0usize;
            for &(rows, cols) in dims.iter().take(layer) {
                let blocks = rows
                    .checked_mul(cols.div_ceil(block))
                    .ok_or_else(|| overflow(dims))?;
                offset = offset.checked_add(blocks).ok_or_else(|| overflow(dims))?;
            }
            let Some(&(_, cols)) = dims.get(layer) else {
                return Err(Error::Shape {
                    what: "block_lambdas",
                    expected: layer.saturating_add(1),
                    got: dims.len(),
                });
            };
            let blocks = cols.div_ceil(block);
            row.checked_mul(blocks)
                .and_then(|row_blocks| offset.checked_add(row_blocks))
                .and_then(|base| base.checked_add(col / block))
                .ok_or_else(|| overflow(dims))
        }
    }
}
