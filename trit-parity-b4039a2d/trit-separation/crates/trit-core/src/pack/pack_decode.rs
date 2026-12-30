use super::{COMBINATIONS, PackError, TRITS_PER_BYTE};
use crate::value::Ternary;
use alloc::vec::Vec;

pub(super) static EXPAND: [[Ternary; TRITS_PER_BYTE]; COMBINATIONS as usize] = build_expand();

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

/// 解码前 `len` 个 trit；`bytes` 里没被用到的尾部 trit 会被丢弃。
///
/// 宽松路径：不校验 padding 是否 canonical，也允许 `bytes` 长于 `len` 所需。
/// 需要严格校验时用 [`super::unpack_canonical`]。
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
    // 未解码的尾部字节也必须按原顺序拒绝非法码。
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
    let (chunks, _) = out[..full * TRITS_PER_BYTE].as_chunks_mut::<TRITS_PER_BYTE>();
    for (chunk, &byte) in chunks.iter_mut().zip(&bytes[..full]) {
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
