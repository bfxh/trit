//! 结构编辑单切分入口（实现位于 `structural_body.rs`）。
#[path = "structural_body.rs"]
mod body;
pub(crate) use body::run;
