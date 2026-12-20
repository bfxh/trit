//! `alloc` 下的 5-trit/byte 打包与严格解码；无分配路径见 [`crate::pack`]。

use super::{COMBINATIONS, PackError, Packed5, TRITS_PER_BYTE, pack_into};
use crate::value::Ternary;
use alloc::{vec, vec::Vec};

/// 合法字节 `0..243` 展开成 5 个 trit 的查表；解码主循环不再做除法和分支。
static EXPAND: [[Ternary; TRITS_PER_BYTE]; COMBINATIONS as usize] = build_expand();

const fn build_expand() -> [[Ternary; TRITS_PER_BYTE]; COMBINATIONS as usize] {
    let mut table = [[Ternary::False; TRITS_PER_BYTE]; COMBINATIONS as usize];
    let mut byte = 0usize;
    while byte < COMBINATIONS as usize {
        let mut rest = byte as u16;
        let mut i = 0;
        while i < TRITS_PER_BYTE {
            table[byte][i] = match rest % 3 {
                0 => Ternary::False,
                1 => Ternary::Unknown,
                _ => Ternary::True,
            };
            rest /= 3;
            i += 1;
        }
        byte += 1;
    }
    table
}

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
    let full = len / TRITS_PER_BYTE;
    let rem = len % TRITS_PER_BYTE;
    let needed = len.div_ceil(TRITS_PER_BYTE);
    let mut out = Vec::with_capacity(len);
    // 边校验边解码，避免为验证再多扫一遍字节；同时保持原顺序报第一个非法字节。
    for &byte in &bytes[..full] {
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        out.extend_from_slice(&EXPAND[byte as usize]);
    }
    if rem != 0 {
        let byte = bytes[full];
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        out.extend_from_slice(&EXPAND[byte as usize][..rem]);
    }
    // 保持既有语义：即使尾部字节不会被解码，也要按原顺序找出第一个非法字节。
    if let Some(&byte) = bytes[needed..]
        .iter()
        .find(|&&byte| u16::from(byte) >= COMBINATIONS)
    {
        return Err(PackError::InvalidByte(byte));
    }
    Ok(out)
}

/// 无分配解码：把 `bytes` 的前 `len` 个 trit 写进调用方给的 `out[..len]`。
///
/// 宽松路径，语义与 [`unpack`] 相同：`bytes` 可长于所需、不校验 padding，
/// 但即使尾部不会被解码，也会按原顺序拒绝其中的非法字节。
/// 若返回错误，`out` 中已解码的前缀可能已被写入。
pub fn unpack_into(bytes: &[u8], len: usize, out: &mut [Ternary]) -> Result<(), PackError> {
    if len > bytes.len() * TRITS_PER_BYTE {
        return Err(PackError::Length {
            expected: len,
            available: bytes.len() * TRITS_PER_BYTE,
        });
    }
    if out.len() < len {
        return Err(PackError::Length {
            expected: len,
            available: out.len(),
        });
    }
    let full = len / TRITS_PER_BYTE;
    let rem = len % TRITS_PER_BYTE;
    let needed = len.div_ceil(TRITS_PER_BYTE);
    for (chunk, &byte) in out[..full * TRITS_PER_BYTE]
        .chunks_exact_mut(TRITS_PER_BYTE)
        .zip(&bytes[..full])
    {
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        chunk.copy_from_slice(&EXPAND[byte as usize]);
    }
    if rem != 0 {
        let byte = bytes[full];
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        let start = full * TRITS_PER_BYTE;
        out[start..len].copy_from_slice(&EXPAND[byte as usize][..rem]);
    }
    if let Some(&byte) = bytes[needed..]
        .iter()
        .find(|&&byte| u16::from(byte) >= COMBINATIONS)
    {
        return Err(PackError::InvalidByte(byte));
    }
    Ok(())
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
    for &byte in bytes {
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        let digits = &EXPAND[byte as usize];
        let take = TRITS_PER_BYTE.min(len - out.len());
        out.extend_from_slice(&digits[..take]);
        // 未使用的槽位必须是 False；否则不是 canonical 编码
        if take < TRITS_PER_BYTE
            && digits[take..].iter().any(|&digit| digit != Ternary::False)
        {
            return Err(PackError::NonCanonicalPadding(byte));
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
