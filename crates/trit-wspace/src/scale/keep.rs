//! 任务缩放对 f32 偏置的保留判定：只看实际命中任务差分的 λ。

mod checked;
use super::{UnitPattern, edit_key, pattern_lambda};
use crate::task::TaskVector;
pub(super) use checked::{layers, units};

fn positive(lambda: f32) -> bool {
    lambda > 0.0
}

pub(super) fn rows_patterns(vector: &TaskVector, patterns: &[UnitPattern]) -> bool {
    let ok = |layer: usize, row: usize| positive(pattern_lambda(patterns, &[layer, row]));
    vector.edits().iter().all(|edit| {
        let (layer, row, _) = edit_key(edit);
        ok(layer, row)
    }) && vector
        .scales()
        .iter()
        .all(|(layer, row, _)| ok(*layer, *row))
        && vector
            .bias_f32()
            .iter()
            .all(|(layer, row, _)| ok(*layer, *row))
}

pub(super) fn blocks_patterns(vector: &TaskVector, patterns: &[UnitPattern], block: usize) -> bool {
    let ok = |layer: usize, row: usize, unit: usize| {
        positive(pattern_lambda(patterns, &[layer, row, unit]))
    };
    vector.edits().iter().all(|edit| {
        let (layer, row, col) = edit_key(edit);
        ok(layer, row, col / block)
    }) && vector
        .scales()
        .iter()
        .all(|(layer, row, _)| ok(*layer, *row, 0))
        && vector
            .bias_f32()
            .iter()
            .all(|(layer, row, _)| ok(*layer, *row, 0))
}

pub(super) fn rows_map(
    vector: &TaskVector,
    lambdas: &std::collections::BTreeMap<(usize, usize), f32>,
) -> bool {
    let ok =
        |layer: usize, row: usize| positive(lambdas.get(&(layer, row)).copied().unwrap_or(1.0));
    vector.edits().iter().all(|edit| {
        let (layer, row, _) = edit_key(edit);
        ok(layer, row)
    }) && vector
        .scales()
        .iter()
        .all(|(layer, row, _)| ok(*layer, *row))
        && vector
            .bias_f32()
            .iter()
            .all(|(layer, row, _)| ok(*layer, *row))
}

pub(super) fn blocks_map(
    vector: &TaskVector,
    lambdas: &std::collections::BTreeMap<(usize, usize, usize), f32>,
    block: usize,
) -> bool {
    let ok = |layer: usize, row: usize, unit: usize| {
        positive(lambdas.get(&(layer, row, unit)).copied().unwrap_or(1.0))
    };
    vector.edits().iter().all(|edit| {
        let (layer, row, col) = edit_key(edit);
        ok(layer, row, col / block)
    }) && vector
        .scales()
        .iter()
        .all(|(layer, row, _)| ok(*layer, *row, 0))
        && vector
            .bias_f32()
            .iter()
            .all(|(layer, row, _)| ok(*layer, *row, 0))
}
