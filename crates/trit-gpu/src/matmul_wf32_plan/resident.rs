//! 常驻前向计划直接复用 `Wf32Plan` 绑定组，换用 64×32 tiled 管线。

use super::Wf32Plan;
use wgpu::ComputePipeline;

impl Wf32Plan<'_> {
    pub(crate) fn encode_tiled64x32(
        &self,
        encoder: &mut wgpu::CommandEncoder,
        pipe: &ComputePipeline,
    ) {
        let grid = (
            (self.n as u32).div_ceil(32),
            (self.m as u32).div_ceil(64),
            1,
        );
        let mut pass = encoder.begin_compute_pass(&Default::default());
        pass.set_pipeline(pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(grid.0, grid.1, grid.2);
    }
}
