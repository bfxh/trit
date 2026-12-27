use super::SignedPerm;
use crate::error::{Error, Result};
use crate::net::Layer;

pub(super) fn row_matches(
    src: &Layer,
    src_row: usize,
    row_flip: bool,
    dst: &Layer,
    dst_row: usize,
    q_prev: &SignedPerm,
) -> Result<bool> {
    for (target_col, (&src_col, &col_flip)) in q_prev.perm().iter().zip(q_prev.flip()).enumerate() {
        let a = src.trit(src_row, src_col).ok_or(Error::OutOfBounds {
            layer: 0,
            row: src_row,
            col: src_col,
        })?;
        let b = dst.trit(dst_row, target_col).ok_or(Error::OutOfBounds {
            layer: 0,
            row: dst_row,
            col: target_col,
        })?;
        let a = if row_flip ^ col_flip { a.neg() } else { a };
        if a != b {
            return Ok(false);
        }
    }
    let bias_a = src.bias_trit(src_row).ok_or(Error::OutOfBounds {
        layer: 0,
        row: src_row,
        col: 0,
    })?;
    let bias_b = dst.bias_trit(dst_row).ok_or(Error::OutOfBounds {
        layer: 0,
        row: dst_row,
        col: 0,
    })?;
    let bias_a = if row_flip { bias_a.neg() } else { bias_a };
    if bias_a != bias_b {
        return Ok(false);
    }
    if src.scale(src_row).map(f32::to_bits) != dst.scale(dst_row).map(f32::to_bits) {
        return Ok(false);
    }
    let mag_a = src.bias_f32().get(src_row).copied();
    let mag_b = dst.bias_f32().get(dst_row).copied();
    match (mag_a, mag_b) {
        (Some(a), Some(b)) => {
            let a = if row_flip { -a } else { a };
            // 与 `Layer` 派生的 PartialEq 同口径：`-0.0 == +0.0`，负号
            // 翻转不应让带符号零的合法对齐被误判为不存在。
            Ok(a == b)
        }
        (None, None) => Ok(true),
        _ => Ok(false),
    }
}
