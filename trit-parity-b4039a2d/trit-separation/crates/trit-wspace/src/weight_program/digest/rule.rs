//! `GaugeRule` 的 FNV-1a 摘要（显式栈遍历，避免深 `Seq` 递归吃栈）。

use crate::gauge::GaugeRule;

use super::{fnv_update, hash_usize};

pub(crate) fn hash_rule(hash: &mut u64, rule: &GaugeRule) {
    // 显式栈前序遍历：手工构造的很深 `Seq` 也不会把摘要递归吃栈打爆。
    let mut stack = vec![rule];
    while let Some(node) = stack.pop() {
        match node {
            GaugeRule::Nop => *hash = fnv_update(*hash, &[0]),
            GaugeRule::SwapAdjacent { layer } => {
                *hash = fnv_update(*hash, &[1]);
                hash_usize(hash, *layer);
            }
            GaugeRule::SwapAdjacentRow { layer, row } => {
                *hash = fnv_update(*hash, &[2]);
                hash_usize(hash, *layer);
                hash_usize(hash, *row);
            }
            GaugeRule::NegateRow { layer, row } => {
                *hash = fnv_update(*hash, &[3]);
                hash_usize(hash, *layer);
                hash_usize(hash, *row);
            }
            GaugeRule::SetScale { layer, row, value } => {
                *hash = fnv_update(*hash, &[4]);
                hash_usize(hash, *layer);
                hash_usize(hash, *row);
                *hash = fnv_update(*hash, value.to_bits().to_le_bytes().as_slice());
            }
            GaugeRule::Seq { first, second } => {
                *hash = fnv_update(*hash, &[5]);
                stack.push(second);
                stack.push(first);
            }
        }
    }
}
