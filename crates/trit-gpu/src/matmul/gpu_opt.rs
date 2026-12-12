//! Optional-feature device request for the opt-in stripe experiments.

use super::gpu::Gpu;

impl Gpu {
    /// Only the opt-in stripe runner requests optional subgroup operations.
    pub(super) async fn from_adapter_opt(
        adapter: wgpu::Adapter,
        try_subgroups: bool,
    ) -> Result<Self, wgpu::RequestDeviceError> {
        let info = adapter.get_info();
        let limits = adapter.limits();
        // fp16 变体需要 SHADER_F16；adapter 不支持时只跑 f32 基线。
        let mut required_features = wgpu::Features::empty();
        if adapter.features().contains(wgpu::Features::SHADER_F16) {
            required_features |= wgpu::Features::SHADER_F16;
        }
        if try_subgroups && adapter.features().contains(wgpu::Features::SUBGROUP) {
            required_features |= wgpu::Features::SUBGROUP;
        }
        let (device, queue) = adapter
            .request_device(&wgpu::DeviceDescriptor {
                required_features,
                required_limits: limits,
                ..Default::default()
            })
            .await?;
        Ok(Self {
            device,
            queue,
            info,
            usage: wgpu::BufferUsages::STORAGE,
        })
    }
}
