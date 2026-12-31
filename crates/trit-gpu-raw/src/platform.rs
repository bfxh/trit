//! 平台选择：Vulkan 平台走原生常驻命令缓冲，其余目标编译为安全回退占位。

#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
#[path = "infer.rs"]
mod infer;
#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "android")))]
#[path = "stub.rs"]
mod stub;
#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
#[path = "vk.rs"]
pub(crate) mod vk;
#[cfg(any(target_os = "windows", target_os = "linux", target_os = "android"))]
pub use infer::RawInfer;
#[cfg(not(any(target_os = "windows", target_os = "linux", target_os = "android")))]
pub use stub::RawInfer;
