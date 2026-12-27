//! 原生 Vulkan 常驻命令缓冲快路径：整段前向只录制一次，稳态仅上传输入、提交并回读。
//!
//! `trit-gpu` 禁止 unsafe；这里集中封装 ash/naga。所有 Vulkan 对象都只指向调用方
//! 持有的 wgpu 缓冲（通过 hal raw handle 取得），自建资源（staging、参数、part、
//! 描述符与管道）在 `RawInfer` 释放时销毁，不会触碰 wgpu 自己的设备或缓冲。

mod infer;
mod vk;

pub use infer::RawInfer;

/// 一个投影计划的三个缓冲：双导轨权重位平面 + 激活缓冲。
pub struct ProjBuf<'a> {
    pub ap: &'a wgpu::Buffer,
    pub an: &'a wgpu::Buffer,
    pub b: &'a wgpu::Buffer,
}

/// 构造原生常驻命令缓冲所需的 wgpu 资源与形状。
pub struct RawCfg<'a> {
    pub instance: &'a wgpu::Instance,
    pub device: &'a wgpu::Device,
    pub queue: &'a wgpu::Queue,
    pub tokens: u32,
    pub d: u32,
    pub f: u32,
    pub dh: u32,
    pub bh: u32,
    pub seq: u32,
    pub attn_d: u32,
    pub causal: bool,
    pub attn_scale: f32,
    /// `[x, gain, bias, xh, rstd, y]`
    pub ln1: [&'a wgpu::Buffer; 6],
    pub ln2_x: &'a wgpu::Buffer,
    pub ln2_gain: &'a wgpu::Buffer,
    pub ln2_bias: &'a wgpu::Buffer,
    pub qkv_out: [&'a wgpu::Buffer; 3],
    pub proj: [ProjBuf<'a>; 6],
    pub scales: [&'a wgpu::Buffer; 6],
}
