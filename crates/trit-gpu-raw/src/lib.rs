//! 原生 Vulkan 常驻命令缓冲快路径：整段前向只录制一次，稳态仅上传输入、提交并回读。
//! `trit-gpu` 禁止 unsafe；这里集中封装 ash/naga，资源在 `RawInfer` 释放时销毁。

mod cfg;
mod identity;
mod platform;

pub use cfg::{AttnShape, ProjBuf, RawCfg};
pub use identity::{RawDeviceIdentity, query_device_identity};
pub use platform::RawInfer;
