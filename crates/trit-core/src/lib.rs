//! 三值逻辑核心：值、代数、AST、解析器、位并行表示与二进制互操作。
//!
//! `std`（默认）提供完整 API 面。`default-features = false` 时只编译
//! **no_std 子集**：`value`（三值取值）、`pack`（5 trits/byte 线格式）、
//! `quant`（三值量化）。AST / 解析器 / 拓扑 / 指纹 / 并行等需要 std 的模块
//! 在 no_std 下不参与编译。
#![cfg_attr(not(feature = "std"), no_std)]
#![forbid(unsafe_code)]

#[cfg(feature = "alloc")]
extern crate alloc;

#[cfg(feature = "std")]
pub mod algebra;
#[cfg(feature = "std")]
pub mod ast;
#[cfg(feature = "std")]
pub mod bits;
#[cfg(feature = "std")]
pub mod bulk;
#[cfg(feature = "std")]
pub mod fingerprint;
#[cfg(feature = "std")]
pub mod limits;
pub mod pack;
#[cfg(feature = "std")]
pub mod parallel;
#[cfg(feature = "std")]
pub mod parser;
#[cfg(feature = "alloc")]
pub mod quant;
#[cfg(feature = "std")]
pub mod topology;
#[cfg(feature = "std")]
pub mod tristate;
pub mod value;

#[cfg(feature = "std")]
pub use algebra::Algebra;
#[cfg(feature = "std")]
pub use ast::{Expr, VarNameError};
#[cfg(feature = "std")]
pub use bits::{BitPlane, TriBit, TruthTable};
#[cfg(feature = "std")]
pub use bulk::{TriVec, TriVecError};
#[cfg(feature = "std")]
pub use limits::{LimitError, Limits, check_expr, check_vars, checked_pow3};
#[cfg(feature = "std")]
pub use parser::Parser;
#[cfg(feature = "std")]
pub use topology::{TernaryEdge, TernaryTopology, TopologyError};
#[cfg(feature = "std")]
pub use tristate::{
    BusError, LaneConflict, TriState, TriStateBus, TriStateConflict, TriStateDriver,
    resolve_drivers,
};
pub use value::Ternary;
