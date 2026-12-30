//! softplus（从 `energy.rs` 拆出，控制单文件行数）。

mod poly;
pub use poly::softplus_reference;

pub(super) fn softplus(value: f32) -> f32 {
    poly::softplus(value)
}
