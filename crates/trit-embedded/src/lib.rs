//! no_std 三值推理内核。
//!
//! 目标平台是 Cortex-M / RISC-V 这类没有 std 的 MCU：
//!
//! - 权重按 `trit-core::pack` 的 **5 trits/byte** 线格式存储（1.6 bit/trit）；
//! - GEMV 用 `3^5 = 243` 项查表，把「三值乘加」换成「查表 + 加法」，全链路无乘法器；
//! - 所有缓冲区由调用方提供，库本身不做堆分配。
//!
//! 与 `trit-ops::TryteMatrix` 的算法逐项一致；差异只在「表放哪、由谁分配」。
//! 对拍判据见 `tests/parity.rs`。

#![cfg_attr(not(test), no_std)]
#![forbid(unsafe_code)]

pub mod gemv;

pub use gemv::{
    Shape, TRITS_PER_BYTE, TRYTE_STATES, build_tables_f32, build_tables_q16, gemv_f32, gemv_q16,
    pack_rows_i8,
};

/// 内核错误。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
    /// 行数或列数为 0。
    ZeroDim,
    /// 激活长度与 `cols` 不符。
    InputLen {
        /// 期望长度。
        expected: usize,
        /// 实际长度。
        actual: usize,
    },
    /// 输出长度与 `rows` 不符。
    OutputLen {
        /// 期望长度。
        expected: usize,
        /// 实际长度。
        actual: usize,
    },
    /// scratch 表长度不足。
    ScratchLen {
        /// 期望长度。
        expected: usize,
        /// 实际长度。
        actual: usize,
    },
    /// 权重字节数不足。
    WeightLen {
        /// 期望字节数。
        expected: usize,
        /// 实际字节数。
        actual: usize,
    },
    /// 打包输入里出现 `-1/0/+1` 之外的值。
    InvalidTrit {
        /// 元素下标。
        index: usize,
        /// 非法值。
        value: i8,
    },
    /// 权重里出现 `243..=255` 的非法字节。
    InvalidWeightByte {
        /// 字节下标。
        index: usize,
        /// 非法字节。
        byte: u8,
    },
}

impl core::fmt::Display for Error {
    fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
        match self {
            Self::ZeroDim => f.write_str("行数或列数为 0"),
            Self::InputLen { expected, actual } => {
                write!(f, "激活长度不符：期望 {expected}，实际 {actual}")
            }
            Self::OutputLen { expected, actual } => {
                write!(f, "输出长度不符：期望 {expected}，实际 {actual}")
            }
            Self::ScratchLen { expected, actual } => {
                write!(f, "scratch 表太短：需要 {expected} 项，实际 {actual}")
            }
            Self::WeightLen { expected, actual } => {
                write!(f, "权重字节不足：需要 {expected}，实际 {actual}")
            }
            Self::InvalidTrit { index, value } => {
                write!(f, "第 {index} 个 trit 非法：{value}（只允许 -1/0/+1）")
            }
            Self::InvalidWeightByte { index, byte } => {
                write!(f, "第 {index} 个权重字节非法：{byte}（只允许 0..=242）")
            }
        }
    }
}

impl core::error::Error for Error {}
