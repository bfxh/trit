use super::Wf32Plan;
use wgpu::ComputePipeline;

impl Wf32Plan<'_> {
    pub(crate) fn encode_tiled64x32_in(
        &self,
        pass: &mut wgpu::ComputePass<'_>,
        pipe: &ComputePipeline,
    ) {
        let grid = (
            (self.n as u32).div_ceil(32),
            (self.m as u32).div_ceil(64),
            1,
        );
        pass.set_pipeline(pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(grid.0, grid.1, grid.2);
    }
}
