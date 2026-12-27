//! 行操作分类辅助：三值权重、偏置 trit、scale 与 bias_f32 一起比较/指纹。

use crate::net::Layer;

pub(super) fn row_eq(left: &Layer, left_row: usize, right: &Layer, right_row: usize) -> bool {
    left.row(left_row) == right.row(right_row)
        && left.bias_trit(left_row) == right.bias_trit(right_row)
        && left.scale(left_row).map(f32::to_bits) == right.scale(right_row).map(f32::to_bits)
        && row_bias_f32_eq(left, left_row, right, right_row)
}

pub(super) fn row_eq_negated(
    left: &Layer,
    left_row: usize,
    right: &Layer,
    right_row: usize,
) -> bool {
    let same_weights = match (left.row(left_row), right.row(right_row)) {
        (Some(a), Some(b)) => a.iter().map(|trit| trit.neg()).eq(b.iter().copied()),
        _ => false,
    };
    let same_f32 = match (
        left.bias_f32().get(left_row),
        right.bias_f32().get(right_row),
    ) {
        (None, None) => true,
        (Some(a), Some(b)) => (-*a).to_bits() == b.to_bits(),
        _ => false,
    };
    same_weights
        && left.bias_trit(left_row).map(|trit| trit.neg()) == right.bias_trit(right_row)
        && left.scale(left_row).map(f32::to_bits) == right.scale(right_row).map(f32::to_bits)
        && same_f32
}

pub(super) fn bias_f32_eq(left: &Layer, right: &Layer) -> bool {
    left.bias_f32().len() == right.bias_f32().len()
        && left
            .bias_f32()
            .iter()
            .zip(right.bias_f32())
            .all(|(a, b)| a.to_bits() == b.to_bits())
}

pub(super) fn bias_text(layer: &Layer, row: usize) -> String {
    let trit = layer
        .bias_trit(row)
        .map(|trit| trit.to_string())
        .unwrap_or_default();
    if layer.bias_f32().is_empty() {
        return trit;
    }
    let hash = fnv(0xcbf2_9ce4_8422_2325_u64, &bias_f32_bytes(layer));
    format!("{trit}|f32:{hash:016x}")
}

pub(super) fn row_pair(layer: &Layer, a: usize, b: usize) -> String {
    format!(
        "{}/{}",
        row_fingerprint(layer, a),
        row_fingerprint(layer, b)
    )
}

pub(super) fn row_fingerprint(layer: &Layer, row: usize) -> String {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    if let Some(trits) = layer.row(row) {
        for trit in trits {
            hash = fnv(hash, &[trit.to_i8() as u8]);
        }
    }
    if let Some(bias) = layer.bias_trit(row) {
        hash = fnv(hash, &[bias.to_i8() as u8]);
    }
    if let Some(scale) = layer.scale(row) {
        hash = fnv(hash, &scale.to_bits().to_le_bytes());
    }
    if let Some(value) = layer.bias_f32().get(row) {
        hash = fnv(hash, &value.to_bits().to_le_bytes());
    }
    format!("{hash:016x}")
}

fn row_bias_f32_eq(left: &Layer, left_row: usize, right: &Layer, right_row: usize) -> bool {
    match (
        left.bias_f32().get(left_row),
        right.bias_f32().get(right_row),
    ) {
        (None, None) => true,
        (Some(a), Some(b)) => a.to_bits() == b.to_bits(),
        _ => false,
    }
}

fn bias_f32_bytes(layer: &Layer) -> Vec<u8> {
    layer
        .bias_f32()
        .iter()
        .flat_map(|value| value.to_bits().to_le_bytes())
        .collect()
}

fn fnv(mut hash: u64, bytes: &[u8]) -> u64 {
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}
