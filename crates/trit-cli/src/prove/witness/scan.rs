//! 赋值搜索分四块：调度、完备网格、次数上界、递归穷举。

mod complete;
mod degree;
mod drive;
mod outcome;
mod walk;

pub(in crate::prove) use complete::{bounds, rerun};
pub(in crate::prove) use drive::{decide, search};
pub(in crate::prove) use outcome::Outcome;

#[cfg(test)]
mod tests;
