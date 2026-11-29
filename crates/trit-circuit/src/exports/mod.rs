//! 公开 API 的再导出；按 SAT feature 拆成两个实现文件。

mod core;
#[cfg(feature = "sat")]
mod sat;

pub use core::*;
#[cfg(feature = "sat")]
pub use sat::*;
