//! 三值 CPU 稠密 GEMM：把「每个点积 4 组 AND + POPC」的位并行拼成矩阵乘。
//!
//! 口径先说清楚：
//!
//! - 输入是 `{-1, 0, +1}`，每个 trit 用双导轨 2 bit 存（`pos` / `neg` 两张平面），
//!   与 `trit-dot` 的点积同一套编码；`+1 → pos=1`、`-1 → neg=1`、`0 → 两位都 0`。
//! - 一个 `(i, j)` 输出就是一条三值点积，`k` 个 trit 折成 `k/64` 个字：
//!   `dot = Σ (a⁺b⁺ | a⁻b⁻) − Σ (a⁺b⁻ | a⁻b⁺)` 的 popcount 差。
//! - 乘法数不是 0：位并行只是把「64 个 MAC」折成 4 条 AND + 4 条 POPC，
//!   逐字算是 `k/64` 轮，所以理论加速上限是 64×（不是无穷大）。
//!
//! 与既有件的关系：`trit-dot` 给单条点积的位并行与 `popcnt` 派发，`trit-gpu` 给 WGSL 内核的真机对照；
//! 本 crate 只补 **CPU 侧的稠密 GEMM 形状**——行并行、逐行缓存 A 的导轨、B 按列打包顺序扫。
//!
//! 边界：只做 `C = A·B` 的整数结果，不做量化、不做 `f32` 累加、不做转置融合，也不搜块大小；
//! `f32` 只出现在 `report` 的对照读数里，不是一条可调用的乘积路径。
//!
//! ```text
//! cargo run --release -p trit-gemm -- bench 512
//! cargo run --release -p trit-gemm -- check
//! ```

#![forbid(unsafe_code)]

pub mod kernel;
pub mod pack;
pub mod report;

pub use kernel::{auto_threads, gemm, gemm_naive, gemm_packed, gemm_packed_threads};
pub use pack::{GemmError, PackedMatrix, pack_cols, pack_rows};
