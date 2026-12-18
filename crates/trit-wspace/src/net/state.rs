//! `Net::state_hash`：行为状态哈希（FNV-1a 64；scale 是规范自由度，故意排除）。

use super::{Net, fnv};

mod key;

impl Net {
    /// 行为状态哈希：只覆盖权重与偏置（scale 是规范自由度，故意排除）。
    #[must_use]
    pub fn state_hash(&self) -> u64 {
        let mut hash = 0xcbf2_9ce4_8422_2325_u64;
        hash = fnv(hash, &(self.layers.len() as u64).to_le_bytes());
        for layer in &self.layers {
            hash = fnv(hash, &(layer.rows as u64).to_le_bytes());
            hash = fnv(hash, &(layer.cols as u64).to_le_bytes());
            hash = fnv(hash, &[u8::from(layer.resid)]);
            for trit in &layer.trits {
                hash = fnv(hash, &[trit.to_i8() as u8]);
            }
            for trit in &layer.bias {
                hash = fnv(hash, &[trit.to_i8() as u8]);
            }
        }
        hash
    }
}
