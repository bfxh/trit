//! 合并 target：核心数据模型、逐点 diff 与位级/残差操作。
//! 原测试文件留在 `tests/` 顶层，通过 `#[path]` 作为模块编进来；`autotests = false`
//! 使 Cargo 不再把每个文件当独立二进制链接。

#[path = "../activations.rs"]
mod activations;
#[path = "../activations_limit.rs"]
mod activations_limit;
#[path = "../activations_mask.rs"]
mod activations_mask;
#[path = "../bits_exact.rs"]
mod bits_exact;
#[path = "../delta.rs"]
mod delta;
#[path = "../diff_exact.rs"]
mod diff_exact;
#[path = "../diff_exact_rows.rs"]
mod diff_exact_rows;
#[path = "../diff_pointwise.rs"]
mod diff_pointwise;
#[path = "../f32_scale_bits.rs"]
mod f32_scale_bits;
#[path = "../mag_clear.rs"]
mod mag_clear;
#[path = "../merge_bias_f32.rs"]
mod merge_bias_f32;
#[path = "../negate_bias.rs"]
mod negate_bias;
#[path = "../residual.rs"]
mod residual;
#[path = "../residual_gauge.rs"]
mod residual_gauge;
#[path = "../swap_rows_f32.rs"]
mod swap_rows_f32;
#[path = "../tile_edit.rs"]
mod tile_edit;
