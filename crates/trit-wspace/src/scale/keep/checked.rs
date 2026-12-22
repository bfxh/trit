//! 单位与层缩放的 f32 偏置保留判定：缺失 λ 必须返回 Shape，不得当成正系数。

use super::super::{ScaleUnit, dims};
use super::positive;
use crate::edit::Edit;
use crate::error::{Error, Result};
use crate::task::TaskVector;

pub(crate) fn units(
    vector: &TaskVector,
    lambdas: &[f32],
    dims: &[(usize, usize)],
    unit: ScaleUnit,
) -> Result<bool> {
    let mut keep = true;
    let check = |index: usize| -> Result<bool> {
        let lambda = *lambdas
            .get(index)
            .ok_or_else(|| dims::need_lambda(index, lambdas.len()))?;
        Ok(positive(lambda))
    };
    for edit in vector.edits() {
        let (layer, row, col) = super::edit_key(edit);
        keep &= check(dims::index_of(unit, dims, layer, row, col)?)?;
    }
    for (layer, row, _) in vector.scales() {
        keep &= check(dims::index_of(unit, dims, *layer, *row, 0)?)?;
    }
    for (layer, row, _) in vector.bias_f32() {
        keep &= check(dims::index_of(unit, dims, *layer, *row, 0)?)?;
    }
    Ok(keep)
}

pub(crate) fn layers(vector: &TaskVector, lambdas: &[f32]) -> Result<bool> {
    let mut keep = true;
    let check = |layer: usize| -> Result<bool> {
        let lambda = *lambdas.get(layer).ok_or(Error::Shape {
            what: "layer_lambdas",
            expected: layer.saturating_add(1),
            got: lambdas.len(),
        })?;
        Ok(positive(lambda))
    };
    for edit in vector.edits() {
        let layer = match edit {
            Edit::SetTrit { layer, .. } | Edit::SetBias { layer, .. } => *layer,
            _ => continue,
        };
        keep &= check(layer)?;
    }
    for (layer, _, _) in vector.scales() {
        keep &= check(*layer)?;
    }
    for (layer, _, _) in vector.bias_f32() {
        keep &= check(*layer)?;
    }
    Ok(keep)
}
