//! FNV-1a 64 位内容哈希：整块校验与流式写入共用同一状态机。
//!
//! 只作缓存键/完整性对照，不是密码学散列。

const OFFSET: u64 = 0xcbf2_9ce4_8422_2325;
const PRIME: u64 = 0x0000_0100_0000_01b3;

#[derive(Clone, Copy)]
pub(crate) struct Hasher(u64);

impl Hasher {
    pub(crate) fn new() -> Self {
        Self(OFFSET)
    }

    pub(crate) fn update(&mut self, bytes: &[u8]) {
        for byte in bytes {
            self.0 ^= u64::from(*byte);
            self.0 = self.0.wrapping_mul(PRIME);
        }
    }

    pub(crate) fn finish(self) -> u64 {
        self.0
    }
}

impl Default for Hasher {
    fn default() -> Self {
        Self::new()
    }
}

pub(crate) fn hash64(bytes: &[u8]) -> u64 {
    let mut hasher = Hasher::new();
    hasher.update(bytes);
    hasher.finish()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn chunked_updates_match_the_whole_slice() {
        let payload = b"trit-build: \x00\xff streaming hash";
        let whole = hash64(payload);
        for split in 0..=payload.len() {
            let mut hasher = Hasher::new();
            hasher.update(&payload[..split]);
            hasher.update(&payload[split..]);
            assert_eq!(hasher.finish(), whole, "split at {split}");
        }
    }

    #[test]
    fn empty_input_is_the_offset_basis() {
        assert_eq!(hash64(b""), OFFSET);
    }
}
