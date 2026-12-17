//! 权重程序与 GaugeRule 的 FNV-1a 摘要辅助。

use crate::gauge::GaugeRule;
use crate::trit::Trit;

pub(super) fn fnv_update(mut hash: u64, bytes: &[u8]) -> u64 {
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x100_0000_01b3);
    }
    hash
}

pub(super) fn hash_usize(hash: &mut u64, value: usize) {
    *hash = fnv_update(*hash, &(value as u64).to_le_bytes());
}

pub(super) fn hash_trit(hash: &mut u64, trit: Trit) {
    *hash = fnv_update(*hash, &[trit.to_i8() as u8]);
}

pub(super) fn hash_opt_usize(hash: &mut u64, tag: u8, value: Option<usize>) {
    match value {
        Some(value) => {
            *hash = fnv_update(*hash, &[tag, 1]);
            hash_usize(hash, value);
        }
        None => *hash = fnv_update(*hash, &[tag, 0]),
    }
}

pub(super) fn hash_rule(hash: &mut u64, rule: &GaugeRule) {
    match rule {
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
            hash_rule(hash, first);
            hash_rule(hash, second);
        }
    }
}
