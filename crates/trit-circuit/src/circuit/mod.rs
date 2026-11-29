//! 三值门级电路（网表）的表示、仿真与分析。
//!
//! 子模块：`types`（数据模型/报告）、`sim`（索引化仿真与传播）、
//! `analyze`（3^n 输出域与故障检测）、`graph`（环/拓扑序/扇出）、`validate`（结构校验）、
//! `xpessimism`（用 SAT 区分真 X 与悲观 X）。

mod analyze;
mod api;
pub mod equiv;
mod graph;
mod sim;
mod types;
mod validate;
#[cfg(feature = "sat")]
mod xpessimism;

pub use api::*;
pub(crate) use api::{fanout_counts, topological_order, validate};

#[cfg(any(feature = "sat", test))]
pub(crate) use sim::Simulator;

#[cfg(all(test, feature = "sat"))]
pub(crate) use test_support::simulate_assignment;
#[cfg(test)]
mod sim_tests;
#[cfg(test)]
mod test_support;
#[cfg(test)]
mod tests;
#[cfg(all(test, feature = "sat"))]
mod xpessimism_tests;
