//! 计算量护栏入口（实现拆到 `guard.rs`，守住单文件行数预算）。
mod guard;
pub(crate) use guard::{
    check_localize_work, check_normalize_work, check_probe_work, check_review_work, prepare,
    prepare_learning,
};
