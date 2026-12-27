//! 三值逻辑核心：值、代数、AST、解析器、位并行表示与二进制互操作。
//!
//! `std`（默认）提供完整 API 面；`default-features = false` 时只编译 no_std 子集
//! （`value` / `pack` / `quant`），AST / 解析器 / 拓扑 / 指纹 / 并行等模块不参与编译。
#![cfg_attr(not(feature = "std"), no_std)]
#![forbid(unsafe_code)]

#[cfg(feature = "alloc")]
extern crate alloc;

macro_rules! std_mods {
    ($($name:ident),+ $(,)?) => {
        $(#[cfg(feature = "std")] pub mod $name;)+
    };
}
#[rustfmt::skip]
std_mods!(algebra, ast, bits, bulk, f3, fingerprint, limits, parallel, parser, topology, tristate);
pub mod pack;
#[cfg(feature = "alloc")]
pub mod quant;
pub mod value;

mod reexports;

pub use reexports::*;
