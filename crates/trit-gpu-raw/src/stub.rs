//! 非 Vulkan 平台占位：不持有资源，永远回退 wgpu 路径。

use crate::RawCfg;

/// 占位类型，与 Vulkan 实现同名同签名。
pub struct RawInfer;

impl RawInfer {
    /// 非 Vulkan 平台不启用原生快路径。
    pub fn new(_cfg: &RawCfg<'_>) -> Option<Self> {
        None
    }

    /// 与 Vulkan 实现保持同一签名；实际不会到达。
    pub fn infer(
        &mut self,
        _queue: &wgpu::Queue,
        _device: &wgpu::Device,
        _scales: [&[f32]; 6],
        _lns: [&[f32]; 4],
        _x: &[f32],
        _into: Option<&mut Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        None
    }
}
