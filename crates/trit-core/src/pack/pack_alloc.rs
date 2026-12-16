//! `alloc` 下的 5-trit/byte 打包与严格解码；无分配路径见 [`crate::pack`]。

use super::{COMBINATIONS, PackError, Packed5, TRITS_PER_BYTE, pack_into};
use crate::value::Ternary;
use alloc::{vec, vec::Vec};

/// 把 trit 序列打包成字节；最后不足 5 个的低位补 `F`（解码时按长度截断）。
pub fn pack(values: &[Ternary]) -> Vec<u8> {
    let mut out = vec![0u8; values.len().div_ceil(TRITS_PER_BYTE)];
    // 长度恰好够，`pack_into` 不会失败；保持返回值与旧签名一致。
    let _ = pack_into(values, &mut out);
    out
}

/// 解码前 `len` 个 trit；`bytes` 里没被用到的尾部 trit 会被丢弃。
///
/// 宽松路径：不校验 padding 是否 canonical，也允许 `bytes` 长于 `len` 所需。
/// 需要严格校验时用 [`unpack_canonical`]。
pub fn unpack(bytes: &[u8], len: usize) -> Result<Vec<Ternary>, PackError> {
    if len > bytes.len() * TRITS_PER_BYTE {
        return Err(PackError::Length {
            expected: len,
            available: bytes.len() * TRITS_PER_BYTE,
        });
    }
    let mut out = Vec::with_capacity(len.min(bytes.len() * TRITS_PER_BYTE));
    for byte in bytes {
        if u16::from(*byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(*byte));
        }
        let mut rest = u16::from(*byte);
        for _ in 0..TRITS_PER_BYTE {
            out.push(match rest % 3 {
                0 => Ternary::False,
                1 => Ternary::Unknown,
                _ => Ternary::True,
            });
            rest /= 3;
        }
    }
    out.truncate(len);
    Ok(out)
}

/// 严格解码：字节数必须精确等于 `len.div_ceil(5)`，且尾部填充必须是 `False`。
///
/// 这是**唯一**能保证「同一逻辑值只有一种字节表示」的入口。
/// 用宽松的 [`unpack`] 接受非规范输入，会让同一序列出现多种字节串，
/// 进而破坏哈希、签名与相等比较。
pub fn unpack_canonical(bytes: &[u8], len: usize) -> Result<Vec<Ternary>, PackError> {
    let expected = len.div_ceil(TRITS_PER_BYTE);
    if bytes.len() != expected {
        return Err(PackError::WrongByteCount {
            expected,
            actual: bytes.len(),
        });
    }
    let mut out = Vec::with_capacity(len);
    for byte in bytes {
        let packed = Packed5::try_new(*byte)?;
        let take = TRITS_PER_BYTE.min(len - out.len());
        for i in 0..take {
            out.push(packed.digit(i));
        }
        // 未使用的槽位必须是 False；否则不是 canonical 编码
        for i in take..TRITS_PER_BYTE {
            if packed.digit(i) != Ternary::False {
                return Err(PackError::NonCanonicalPadding(*byte));
            }
        }
    }
    Ok(out)
}

/// 变长、canonical 的 5-trit/byte 序列。
///
/// 构造期一次性校验：字节数精确、每个字节 `< 243`、尾部填充为 `False`。
/// 之后 [`Packed5Vec::get`] 不再做任何检查。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Packed5Vec {
    len: usize,
    bytes: Vec<u8>,
}

impl Packed5Vec {
    /// 由 trit 序列构造；输出恒为 canonical。
    pub fn from_trits(values: &[Ternary]) -> Self {
        Self {
            len: values.len(),
            bytes: pack(values),
        }
    }

    /// 外部字节入口：校验字节数、非法码与 padding。
    pub fn try_from_bytes(bytes: Vec<u8>, len: usize) -> Result<Self, PackError> {
        // 复用严格解码走一遍校验，避免两套规则各写一遍
        unpack_canonical(&bytes, len)?;
        Ok(Self { len, bytes })
    }

    /// trit 个数。
    pub fn len(&self) -> usize {
        self.len
    }

    /// 是否为空。
    pub fn is_empty(&self) -> bool {
        self.len == 0
    }

    /// canonical 字节视图。
    pub fn as_bytes(&self) -> &[u8] {
        &self.bytes
    }

    /// 取第 `index` 个 trit；越界返回 `None`。
    pub fn get(&self, index: usize) -> Option<Ternary> {
        if index >= self.len {
            return None;
        }
        let byte = *self.bytes.get(index / TRITS_PER_BYTE)?;
        // 构造期已保证 byte < 243
        Some(Packed5(byte).digit(index % TRITS_PER_BYTE))
    }

    /// 展开成 trit 向量。
    pub fn unpack(&self) -> Vec<Ternary> {
        (0..self.len).filter_map(|i| self.get(i)).collect()
    }
}
