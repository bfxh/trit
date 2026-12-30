//! 5 trits / byte 打包（线格式契约的唯一实现；`trit-codec` 与 `trit-export` 都用它）。
//!
//! `3^5 = 243 ≤ 256`，所以一个字节正好放 5 个 trit（低位在前），密度 **1.6 bit/trit**。
//! 对比本仓双导轨表示（2 bit/trit）省 20%；对比文本 `0/1/X`（1 byte/trit）省 80%。
//! 代价是每个字节有 13 个不可达值（243..=255），解码时必须拒绝。
//!
//! # 线格式（wire format，稳定契约）
//!
//! 这一节是**格式契约**，改动它等于改格式，必须走新版本号而不是原地调整。
//!
//! 1. **数字映射**：`False = 0`、`Unknown = 1`、`True = 2`。
//!    与 [`crate::value::Ternary`] 的枚举序号一致，但**不要依赖** `Ternary` 的 serde 表示——那是另一套编码。
//! 2. **低位 trit 优先**：一个字节内 `trit[0]` 是最低有效位，权重 `3^0`；
//!    `trit[4]` 权重 `3^4 = 81`。因此 `byte = Σ trit[i] · 3^i`。
//! 3. **合法字节**：`0..=242`。`243..=255` 是非法码，解码必须返回
//!    [`PackError::InvalidByte`]，不得折叠成某个逻辑值。
//! 4. **尾部填充**：最后一个字节里未被使用的 trit 槽位**必须是 `False`（0）**。
//!    编码器总是输出这种 canonical 形式；解码器用 [`unpack_canonical`] 可以拒绝非规范输入。
//! 5. **长度规则**：`len` 个 trit 的 canonical 字节数是 `len.div_ceil(5)`。
//!    [`pack`] 输出的字节数恒等于它；[`unpack_canonical`] 要求输入字节数精确等于它。
//! 6. **字节序**：字节之间按序列顺序排列（第 0 个字节在前）。
//!    本格式**不**定义多字节整数的字节序，也不把 Rust 内存布局当格式。
//!
//! # 两套入口
//!
//! - [`pack`] / [`unpack`]：宽松路径，保留给既有调用方。`unpack` 允许 `bytes` 比
//!   `len` 所需的多，多余的尾部 trit 被丢弃，**不检查** padding 是否规范。
//! - [`Packed5`] / [`Packed5Vec`] / [`unpack_canonical`]：严格路径。构造期一次性
//!   校验字节范围与 padding，之后访问不再重复检查。

/// 5-trit/byte 打包的线格式错误（契约见模块文档；从 `trit-codec::PackError`
/// 的 pack 侧变体下沉而来，语义不变）。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum PackError {
    /// 字节落在 243..=255，不是合法的 5-trit 组合。
    #[error("非法字节 {0}：5 个 trit 只能表示 0..=242")]
    InvalidByte(u8),
    /// 最后一个字节里未使用的 trit 槽位不是 `False`，不是 canonical 编码。
    #[error("非规范尾部填充（字节 {0}）：未使用的 trit 槽位必须是 False")]
    NonCanonicalPadding(u8),
    /// 字节数与声明的 trit 长度不匹配。
    #[error("字节数不符：期望 {expected} 字节，实际 {actual}")]
    WrongByteCount {
        /// 期望的字节数。
        expected: usize,
        /// 实际字节数。
        actual: usize,
    },
    /// 请求的 trit 数超过字节容量。
    #[error("长度不足：需要 {expected} 个 trit，容量只有 {available}")]
    Length {
        /// 请求的 trit 数。
        expected: usize,
        /// 字节实际能表示的 trit 数。
        available: usize,
    },
}

#[cfg(all(test, feature = "alloc"))]
use crate::value::Ternary;

mod pack_encode;
pub use pack_encode::{Packed5, dual_rail_bytes, pack_into};
#[cfg(feature = "alloc")]
mod pack_alloc;
#[cfg(feature = "alloc")]
mod pack_decode;
#[cfg(feature = "alloc")]
pub use pack_alloc::{Packed5Vec, pack, unpack_canonical};
#[cfg(feature = "alloc")]
pub use pack_decode::{unpack, unpack_into};

/// 一个字节能装几个 trit。
pub const TRITS_PER_BYTE: usize = 5;

/// 每字节最多表示的组合数。
pub const COMBINATIONS: u16 = 243;

#[cfg(all(test, feature = "alloc"))]
mod tests {
    use super::*;

    #[test]
    fn five_trits_fit_in_one_byte() {
        // TTTTT = 2 + 6 + 18 + 54 + 162 = 242，是最后一个合法字节。
        let all_true = [Ternary::True; 5];
        assert_eq!(pack(&all_true), vec![242]);
        assert_eq!(unpack(&[242], 5).unwrap(), all_true.to_vec());
    }

    #[test]
    fn low_digit_comes_first() {
        // 低位在前：第一个 trit 是 1 的系数。
        assert_eq!(
            pack(&[
                Ternary::False,
                Ternary::False,
                Ternary::False,
                Ternary::False,
                Ternary::True
            ]),
            vec![162]
        );
        assert_eq!(pack(&[Ternary::True]), vec![2]);
    }

    #[test]
    fn round_trip_with_ragged_tail() {
        let values = [
            Ternary::True,
            Ternary::Unknown,
            Ternary::False,
            Ternary::Unknown,
            Ternary::True,
            Ternary::True,
            Ternary::False,
        ];
        let bytes = pack(&values);
        assert_eq!(bytes.len(), 2);
        assert_eq!(unpack(&bytes, values.len()).unwrap(), values.to_vec());
        // 尾部未使用的 trit 是 F，按容量解码会多出来。
        assert_eq!(unpack(&bytes, 10).unwrap()[7..], [Ternary::False; 3]);
    }

    #[test]
    fn invalid_byte_is_rejected() {
        assert!(matches!(
            unpack(&[243], 5),
            Err(PackError::InvalidByte(243))
        ));
        assert!(matches!(
            unpack(&[255], 5),
            Err(PackError::InvalidByte(255))
        ));
    }

    #[test]
    fn length_is_checked() {
        assert!(matches!(unpack(&[0], 6), Err(PackError::Length { .. })));
    }

    #[test]
    fn unpack_into_matches_loose_path_and_checks_tail() {
        let values = [
            Ternary::True,
            Ternary::Unknown,
            Ternary::False,
            Ternary::Unknown,
            Ternary::True,
            Ternary::True,
            Ternary::False,
        ];
        let bytes = pack(&values);
        let mut out = vec![Ternary::Unknown; values.len() + 3];
        unpack_into(&bytes, values.len(), &mut out).unwrap();
        assert_eq!(&out[..values.len()], &values[..]);

        let mut prefix = vec![Ternary::False; 4];
        unpack_into(&bytes, 3, &mut prefix).unwrap();
        assert_eq!(prefix[..3], unpack(&bytes, 3).unwrap()[..]);

        let mut small = vec![Ternary::False; values.len() - 1];
        assert!(matches!(
            unpack_into(&bytes, values.len(), &mut small),
            Err(PackError::Length { .. })
        ));

        let mut tail_buf = vec![Ternary::False; 5];
        assert!(matches!(
            unpack_into(&[0, 243], 5, &mut tail_buf),
            Err(PackError::InvalidByte(243))
        ));
    }

    #[test]
    fn density_beats_dual_rail() {
        let len = 100;
        assert_eq!(pack(&vec![Ternary::Unknown; len]).len(), len.div_ceil(5));
        assert_eq!(dual_rail_bytes(len), 25);
        assert!(len.div_ceil(5) < dual_rail_bytes(len));
    }

    // ---- 以下为 canonical / Packed5 / Packed5Vec ----

    #[test]
    fn canonical_round_trip_all_lengths() {
        for len in [0usize, 1, 2, 4, 5, 6, 9, 10, 11, 37, 100] {
            let values: Vec<Ternary> = (0..len)
                .map(|i| match (i * 7 + 2) % 3 {
                    0 => Ternary::False,
                    1 => Ternary::Unknown,
                    _ => Ternary::True,
                })
                .collect();
            let bytes = pack(&values);
            assert_eq!(bytes.len(), len.div_ceil(5), "len {len}");
            assert_eq!(unpack_canonical(&bytes, len).unwrap(), values, "len {len}");
            let p = Packed5Vec::from_trits(&values);
            assert_eq!(p.as_bytes(), bytes.as_slice());
            assert_eq!(p.unpack(), values);
        }
    }

    #[test]
    fn canonical_rejects_non_canonical_padding() {
        // len=1 只需 1 个字节，但第二个槽位放了 True（2）而不是 False
        let bad = Packed5::from_digits([
            Ternary::True,
            Ternary::True,
            Ternary::False,
            Ternary::False,
            Ternary::False,
        ]);
        assert_eq!(
            unpack_canonical(&[bad.as_byte()], 1),
            Err(PackError::NonCanonicalPadding(bad.as_byte()))
        );
        // 宽松路径仍接受（记录既有行为，不改）
        assert_eq!(unpack(&[bad.as_byte()], 1).unwrap(), vec![Ternary::True]);
    }

    #[test]
    fn canonical_rejects_wrong_byte_count() {
        assert_eq!(
            unpack_canonical(&[0u8; 3], 5),
            Err(PackError::WrongByteCount {
                expected: 1,
                actual: 3
            })
        );
        assert_eq!(
            unpack_canonical(&[0u8; 1], 6),
            Err(PackError::WrongByteCount {
                expected: 2,
                actual: 1
            })
        );
    }

    #[test]
    fn canonical_rejects_invalid_byte() {
        assert_eq!(
            unpack_canonical(&[243], 5),
            Err(PackError::InvalidByte(243))
        );
    }

    #[test]
    fn packed5_all_243_roundtrip() {
        for code in 0u16..COMBINATIONS {
            let p = Packed5::try_new(code as u8).unwrap();
            assert_eq!(Packed5::from_digits(p.unpack()), p, "code {code}");
        }
        for code in 243u8..=255 {
            assert!(matches!(
                Packed5::try_new(code),
                Err(PackError::InvalidByte(_))
            ));
        }
    }

    #[test]
    fn packed5vec_matches_loose_path() {
        // 差分：严格路径与既有 pack/unpack 在同一输入上必须一致
        let mut state = 0x1234_5678u32;
        for _ in 0..200 {
            let len = (state % 41) as usize;
            let values: Vec<Ternary> = (0..len)
                .map(|_| {
                    state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                    match (state >> 16) % 3 {
                        0 => Ternary::False,
                        1 => Ternary::Unknown,
                        _ => Ternary::True,
                    }
                })
                .collect();
            let bytes = pack(&values);
            assert_eq!(unpack(&bytes, len).unwrap(), values);
            assert_eq!(unpack_canonical(&bytes, len).unwrap(), values);
            assert_eq!(Packed5Vec::from_trits(&values).unpack(), values);
        }
    }

    #[test]
    fn packed5vec_get_is_bounds_checked() {
        let p = Packed5Vec::from_trits(&[Ternary::True, Ternary::Unknown]);
        assert_eq!(p.get(0), Some(Ternary::True));
        assert_eq!(p.get(1), Some(Ternary::Unknown));
        assert_eq!(p.get(2), None);
        assert_eq!(Packed5Vec::from_trits(&[]).len(), 0);
    }
}
