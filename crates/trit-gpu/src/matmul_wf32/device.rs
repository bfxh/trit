use super::Wf32Gpu;

impl Wf32Gpu {
    /// 借用底层 device / queue（给同卡上的其它 plan 用，避免另开逻辑设备）。
    pub fn device(&self) -> &wgpu::Device {
        &self.device
    }

    pub fn queue(&self) -> &wgpu::Queue {
        &self.queue
    }
}
