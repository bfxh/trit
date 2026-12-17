//! softplus（从 `energy.rs` 拆出，控制单文件行数）。

pub(super) fn softplus(value: f32) -> f32 {
    if value > 20.0 {
        value
    } else {
        softplus_exp(value)
    }
}

/// 跨平台确定性的 `exp` / `ln_1p`：std 的 f32 超越函数走平台 libm，
/// 不同 Linux/glibc 版本可能差 1 ulp；Lean 对拍向量要求逐位可复现。
fn softplus_exp(value: f32) -> f32 {
    libm::log1pf(libm::expf(value))
}
