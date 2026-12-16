//! `choices_at_min_layer_key` 的 Lean 对拍探针：保留行表、`allowed`、`kept`、`skipped`，
//! 让示例生成器把 Rust 的实际分支选择和 `WSPGaugeInlineScan.choicesAtMinLayerKey` 逐项对齐。

use super::perm::signed_permutation_layer;
use super::{for_each_signed_permutation, layer_key, signed_permutation_count};
use crate::error::Result;
use crate::net::Layer;
use std::cmp::Ordering;

pub(super) struct ChoicesProbe {
    pub(super) row_keys: Vec<Vec<i8>>,
    pub(super) allowed: Vec<bool>,
    pub(super) kept: Vec<usize>,
    pub(super) skipped: usize,
}

pub(super) fn probe_choices(layer: &Layer, rows: usize) -> ChoicesProbe {
    let count = signed_permutation_count(rows).expect("调用方已检查候选数不溢出");
    if rows == 0 || count == 0 {
        return ChoicesProbe {
            row_keys: Vec::new(),
            allowed: Vec::new(),
            kept: (0..count).collect(),
            skipped: 0,
        };
    }

    let mut best_row: Option<Vec<i8>> = None;
    let mut row_keys: Vec<Vec<i8>> = Vec::with_capacity(rows * 2);
    for row in 0..rows {
        let weights = layer.row(row).expect("行号已检查");
        for sign in 0..2usize {
            let key: Vec<i8> = weights
                .iter()
                .map(|trit| {
                    let signed = if sign == 1 { trit.neg() } else { *trit };
                    signed.to_i8()
                })
                .collect();
            if best_row.as_ref().is_none_or(|best| key < *best) {
                best_row = Some(key.clone());
            }
            row_keys.push(key);
        }
    }
    let best_row = best_row.expect("rows > 0 时至少有 rows × 2 个首行组合");
    let allowed: Vec<bool> = row_keys.iter().map(|key| key == &best_row).collect();

    let mut best_key: Option<Vec<i64>> = None;
    let mut kept: Vec<usize> = Vec::new();
    for_each_signed_permutation(rows, |index, perm, signs| -> Result<()> {
        if !allowed[perm[0] * 2 + usize::from(signs[0])] {
            return Ok(());
        }
        let key = layer_key(&signed_permutation_layer(layer, perm, signs));
        match best_key.as_ref().map(|best| key.cmp(best)) {
            None | Some(Ordering::Less) => {
                best_key = Some(key);
                kept.clear();
                kept.push(index);
            }
            Some(Ordering::Equal) => kept.push(index),
            Some(Ordering::Greater) => {}
        }
        Ok(())
    })
    .expect("枚举不会失败");

    let skipped = count - kept.len();
    ChoicesProbe {
        row_keys,
        allowed,
        kept,
        skipped,
    }
}

/// Rust 侧 `choices_at_min_layer_key` 的逐分支读数，仅用于 Lean 向量对拍。
#[doc(hidden)]
pub fn lean_choices_probe(layer: &Layer) -> (Vec<Vec<i8>>, Vec<bool>, Vec<usize>, usize) {
    let probe = probe_choices(layer, layer.rows());
    (probe.row_keys, probe.allowed, probe.kept, probe.skipped)
}
