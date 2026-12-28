//! 多值逻辑内核的 `trit-gpu-raw` 常驻路径：一份容量规划对应一套常驻 Vulkan 缓冲与
//! 一次录制的命令缓冲，稳态只改映射参数/输入并提交，不再每次调用重建 wgpu 缓冲与绑定组。
//!
//! 覆盖三类内核：`b4.wgsl::b4_ops`、`b4.wgsl::b4_counts` 与 `mv_chain.wgsl::chain_ops`。
//! 容量按需增长（2 的幂），增长时重建该规划并重新录制命令缓冲；参数（op/mode/levels 等）
//! 放在常驻映射 uniform 中，因此同容量内不同运算无需重录。非 Vulkan 平台返回 `None`。

#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
#[path = "mv_b4.rs"]
mod b4;
#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
#[path = "mv_chain.rs"]
mod chain;
#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
#[path = "mv_raw.rs"]
mod raw;

#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
pub use raw::RawMultiValue;

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "android")))]
pub struct RawMultiValue;

#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "android")))]
impl RawMultiValue {
    pub fn new(_instance: &wgpu::Instance, _device: &wgpu::Device) -> Option<Self> {
        None
    }

    pub fn capacities(&self) -> (u32, u32, u32) {
        (0, 0, 0)
    }

    #[allow(clippy::too_many_arguments)]
    pub fn b4_apply(
        &mut self,
        _words: u32,
        _op: u32,
        _mode: u32,
        _a_t: &[u32],
        _a_f: &[u32],
        _b_t: &[u32],
        _b_f: &[u32],
    ) -> Option<(Vec<u32>, Vec<u32>)> {
        None
    }
    pub fn b4_counts(
        &mut self,
        _words: u32,
        _last_mask: u32,
        _t: &[u32],
        _f: &[u32],
    ) -> Option<[u32; 4]> {
        None
    }

    pub fn chain_apply(
        &mut self,
        _levels: u32,
        _op: u32,
        _kind: u32,
        _count: u32,
        _a: &[u32],
        _b: &[u32],
    ) -> Option<Vec<u32>> {
        None
    }
}
