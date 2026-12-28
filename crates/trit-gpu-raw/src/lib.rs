//! 原生 Vulkan 快路径：常驻前向、设备身份与多值内核。
mod cfg; #[rustfmt::skip] mod attn_src;
mod identity;
mod mv;
mod platform;
pub use cfg::{AttnShape, ProjBuf, RawCfg};
pub use identity::{RawDeviceIdentity, query_device_identity};
pub use mv::RawMultiValue;
pub use platform::RawInfer;
