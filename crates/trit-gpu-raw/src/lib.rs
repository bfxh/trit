//! 原生 Vulkan 常驻命令缓冲快路径：整段前向预录制到双槽命令缓冲，稳态仅上传输入、轮换提交并回读。
//!
//! `trit-gpu` 禁止 unsafe；这里集中封装 ash/naga。所有 Vulkan 对象都只指向调用方
//! 持有的 wgpu 缓冲（通过 hal raw handle 取得），自建资源（staging、参数、part、
//! 描述符与管道）在 `RawInfer` 释放时销毁，不会触碰 wgpu 自己的设备或缓冲。

mod cfg;
mod platform;

pub use cfg::{AttnShape, ProjBuf, RawCfg};
pub use platform::RawInfer;
