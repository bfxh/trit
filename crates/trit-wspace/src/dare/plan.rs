//! DARE 完整差分与逐行 scale 写入；重标度溢出检查复用 [`super::scale::rescale`]。

use crate::edit::{Edit, Patch};
use crate::error::Result;
use crate::net::Net;

use super::{DropOutcome, scale};

pub(super) fn full(base: &Net, tuned: &Net) -> Result<DropOutcome> {
    let patch = Patch::diff(base, tuned)?;
    let kept = patch
        .edits()
        .iter()
        .filter(|edit| !matches!(edit, Edit::SetScale { .. }))
        .count();
    Ok(DropOutcome {
        patch,
        dropped: 0,
        kept,
        rescaled_rows: 0,
    })
}

pub(super) fn unscaled(base_scale: f32, tuned_scale: f32) -> Option<f32> {
    (tuned_scale.to_bits() != base_scale.to_bits()).then_some(tuned_scale)
}

/// 写入一行目标 scale；返回该行是否真的做了重标度（用于 `rescaled_rows` 计数）。
pub(super) fn push_row(
    edits: &mut Vec<Edit>,
    layer: usize,
    row: usize,
    base_scale: f32,
    tuned_scale: f32,
    factor: f32,
    rescale_row: bool,
) -> Result<bool> {
    if rescale_row {
        let Some(rescaled) = scale::rescale(tuned_scale, factor, row)? else {
            return Ok(false);
        };
        if rescaled.to_bits() != base_scale.to_bits() {
            edits.push(Edit::SetScale {
                layer,
                row,
                to: rescaled,
            });
        }
        return Ok(true);
    }
    if let Some(to) = unscaled(base_scale, tuned_scale) {
        edits.push(Edit::SetScale { layer, row, to });
    }
    Ok(false)
}

/// 不重标度，只保留与基准不同的 tuned scale。
pub(super) fn push_plain(
    edits: &mut Vec<Edit>,
    layer: usize,
    row: usize,
    base_scale: f32,
    tuned_scale: f32,
) {
    if let Some(to) = unscaled(base_scale, tuned_scale) {
        edits.push(Edit::SetScale { layer, row, to });
    }
}
