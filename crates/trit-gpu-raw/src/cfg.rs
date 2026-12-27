//! 原生 Vulkan 快路径的 wgpu 资源引用与形状前置条件。
/// 一个投影计划的三个缓冲：双导轨权重位平面 + 激活缓冲。
pub struct ProjBuf<'a> {
    pub ap: &'a wgpu::Buffer,
    pub an: &'a wgpu::Buffer,
    pub b: &'a wgpu::Buffer,
}
/// 注意力维度的形状与缩放参数。
pub struct AttnShape {
    pub seq: u32,
    pub attn_d: u32,
    pub causal: bool,
    pub attn_scale: f32,
}
/// 构造原生常驻命令缓冲所需的 wgpu 资源与形状。
pub struct RawCfg<'a> {
    pub instance: &'a wgpu::Instance,
    pub device: &'a wgpu::Device,
    pub tokens: u32,
    pub d: u32,
    pub f: u32,
    pub dh: u32,
    pub bh: u32,
    pub attn: AttnShape,
    /// `[x, gain, bias, xh, rstd, y]`
    pub ln1: [&'a wgpu::Buffer; 6],
    pub ln2_x: &'a wgpu::Buffer,
    pub ln2_gain: &'a wgpu::Buffer,
    pub ln2_bias: &'a wgpu::Buffer,
    pub qkv_out: [&'a wgpu::Buffer; 3],
    pub proj: [ProjBuf<'a>; 6],
    pub scales: [&'a wgpu::Buffer; 6],
}
/// 原生快路径只接受这些维度约束；其余形状原路回退 wgpu。
#[allow(dead_code)]
pub fn shape_supported(tokens: u32, d: u32, f: u32, dh: u32, bh: u32, seq: u32) -> bool {
    tokens > 0 && d > 0 && f > 0 && dh > 0 && bh > 0 && seq > 0 && d % 4 == 0 && f % 32 == 0
}
#[cfg(test)]
mod tests {
    use super::shape_supported;
    #[test]
    fn raw_shape_validation_rejects_unsupported_dimensions() {
        assert!(shape_supported(32, 64, 128, 16, 4, 32));
        assert!(!shape_supported(0, 64, 128, 16, 4, 32));
        assert!(!shape_supported(32, 63, 128, 16, 4, 32));
        assert!(!shape_supported(32, 64, 112, 16, 4, 32));
        assert!(!shape_supported(32, 64, 128, 0, 4, 32));
        assert!(!shape_supported(32, 64, 128, 16, 4, 0));
    }
}
