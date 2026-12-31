//! 原生 Vulkan 常驻命令缓冲快路径（双槽轮换提交）：前向、设备身份与多值内核。
mod cfg; #[rustfmt::skip] mod attn_src;
mod identity;
mod mv;
mod platform;
pub use cfg::{AttnShape, ProjBuf, RawCfg};
pub use identity::{RawDeviceIdentity, query_device_identity};
pub use mv::RawMultiValue;
pub use platform::RawInfer;
