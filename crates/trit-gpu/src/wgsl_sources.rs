//! 生成式 WGSL 的纯源文本入口（无 `gpu` 特性也能构造）。
//!
//! 这些模块原本挂在 `matmul::mask2` 下，但只做字符串渲染、不依赖 wgpu。
//! 提到 crate 顶层后，`tests/wgsl_naga.rs` 可以在默认特性下把
//! arith / colmap / reuse / stripe 的全部变体都交给 Naga 解析并校验。

#[path = "matmul/mask2/arith.rs"]
pub mod arith;
#[path = "matmul/mask2/colmap.rs"]
pub mod colmap;
#[path = "matmul/mask2/reuse.rs"]
pub mod reuse;
#[path = "matmul/mask2/stripe.rs"]
pub mod stripe;
