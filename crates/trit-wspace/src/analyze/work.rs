//! 计算量护栏入口（实现拆到 `guard.rs` / `combination.rs`，守住单文件行数预算）。
mod combination;
mod guard;
pub(crate) use combination::check_combination_work;
#[rustfmt::skip]
pub(crate) use guard::{check_localize_work, check_normalize_work, check_probe_work, check_review_work, prepare, prepare_learning};
