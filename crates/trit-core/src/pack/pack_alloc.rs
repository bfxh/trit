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
            table[byte][i] = Ternary::from_index((rest % 3) as usize);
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
    let _ = pack_into(values, &mut out);
    out
}
/// 宽松解码前 `len` 个 trit；不校验 padding，`bytes` 可长于所需但尾部非法字节仍会被拒绝。
pub fn unpack(bytes: &[u8], len: usize) -> Result<Vec<Ternary>, PackError> {
    let mut out = vec![Ternary::False; len];
    unpack_into(bytes, len, &mut out)?;
    Ok(out)
}
/// 无分配解码到 `out[..len]`；语义同 [`unpack`]，不校验 padding，出错时前缀可能已写入。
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
    if let Some(&byte) = bytes.iter().find(|&&b| u16::from(b) >= COMBINATIONS) {
        return Err(PackError::InvalidByte(byte));
    }
    let full = len / TRITS_PER_BYTE;
    let rem = len % TRITS_PER_BYTE;
    let (chunks, _) = out[..full * TRITS_PER_BYTE].as_chunks_mut::<TRITS_PER_BYTE>();
    for (chunk, &byte) in chunks.iter_mut().zip(&bytes[..full]) {
        chunk.copy_from_slice(&EXPAND[byte as usize]);
    }
    if rem != 0 {
        let start = full * TRITS_PER_BYTE;
        out[start..len].copy_from_slice(&EXPAND[bytes[full] as usize][..rem]);
    }
    Ok(())
}
/// 严格解码：字节数精确等于 `len.div_ceil(5)`，尾部填充必须是 `False`。
/// 这是**唯一**能保证「同一逻辑值只有一种字节表示」的入口。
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
        if take < TRITS_PER_BYTE && digits[take..].iter().any(|&d| d != Ternary::False) {
            return Err(PackError::NonCanonicalPadding(byte));
        }
    }
    Ok(out)
}
/// 变长、canonical 的 5-trit/byte 序列；构造期校验字节数、非法码与 padding。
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
        unpack_canonical(&bytes, len).map(|_| Self { len, bytes })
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
        let byte = *self.bytes.get(index / TRITS_PER_BYTE)?;
        (index < self.len).then(|| Packed5(byte).digit(index % TRITS_PER_BYTE))
    }
    /// 展开成 trit 向量。
    pub fn unpack(&self) -> Vec<Ternary> {
        (0..self.len).filter_map(|i| self.get(i)).collect()
    }
}
