use super::{COMBINATIONS, PackError, TRITS_PER_BYTE};
use crate::value::Ternary;

const POW3: [u16; TRITS_PER_BYTE] = [1, 3, 9, 27, 81];

/// 无分配打包：把 trit 序列写进调用方给的缓冲区。
///
/// 这是 [`super::pack`] 的无 alloc 版本，线格式完全同一套实现。
/// `out.len()` 必须至少为 `values.len().div_ceil(5)`；多余字节不写。
pub fn pack_into(values: &[Ternary], out: &mut [u8]) -> Result<(), PackError> {
    let need = values.len().div_ceil(TRITS_PER_BYTE);
    if out.len() < need {
        return Err(PackError::WrongByteCount {
            expected: need,
            actual: out.len(),
        });
    }
    let (chunks, tail) = values.as_chunks::<TRITS_PER_BYTE>();
    for (slot, chunk) in out.iter_mut().zip(chunks) {
        *slot = digit(chunk[0])
            + 3 * digit(chunk[1])
            + 9 * digit(chunk[2])
            + 27 * digit(chunk[3])
            + 81 * digit(chunk[4]);
    }
    if !tail.is_empty() {
        let mut byte = 0u8;
        let mut power = 1u8;
        for value in tail {
            byte += digit(*value) * power;
            power *= 3;
        }
        out[values.len() / TRITS_PER_BYTE] = byte;
    }
    Ok(())
}

/// 同样内容在双导轨表示下要多少字节（2 bit/trit）。
pub fn dual_rail_bytes(len: usize) -> usize {
    len.div_ceil(4)
}

#[inline(always)]
fn digit(value: Ternary) -> u8 {
    value.index() as u8
}

/// 一个字节里的 5 个 trit。
///
/// 不变量：内部 `u8` 恒 `< 243`。构造函数是唯一的对外入口，
/// 因此 [`Packed5::digit`] 不需要再判非法码。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(transparent)]
pub struct Packed5(pub(super) u8);

impl Packed5 {
    /// 一个 `Packed5` 能装几个 trit。
    pub const CAPACITY: usize = TRITS_PER_BYTE;

    /// 外部字节入口：拒绝 `243..=255`。
    pub fn try_new(byte: u8) -> Result<Self, PackError> {
        if u16::from(byte) >= COMBINATIONS {
            return Err(PackError::InvalidByte(byte));
        }
        Ok(Self(byte))
    }

    /// 由 5 个 trit 构造（低位在前）。
    pub fn from_digits(digits: [Ternary; TRITS_PER_BYTE]) -> Self {
        let mut code = 0u16;
        for (i, d) in digits.iter().enumerate() {
            code += u16::from(digit(*d)) * POW3[i];
        }
        debug_assert!(code < COMBINATIONS);
        Self(code as u8)
    }

    /// 底层字节。
    pub fn as_byte(self) -> u8 {
        self.0
    }

    /// 取第 `index` 个 trit。`index` 必须 `< 5`。
    pub fn digit(self, index: usize) -> Ternary {
        debug_assert!(index < TRITS_PER_BYTE);
        let weight = POW3[index];
        match (u16::from(self.0) / weight) % 3 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        }
    }

    /// 展开成 5 个 trit。
    pub fn unpack(self) -> [Ternary; TRITS_PER_BYTE] {
        core::array::from_fn(|i| self.digit(i))
    }
}
