//! 推理专用常驻 attention：直读三层投影输出与行 scale，直写 O 投影输入缓冲。
use crate::block::Block;
use wgpu::{CommandEncoder, util::DeviceExt};
#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
#[rustfmt::skip]
struct Params {
    bh: u32, seq: u32, d: u32, causal: u32,
    pad0: u32, pad1: u32, pad2: u32, pad3: u32,
    scale: f32, pad4: f32, pad5: f32, pad6: f32,
}
pub(super) fn attn_grid(seq: usize, bh: usize) -> (u32, u32) {
    (bh as u32, seq.div_ceil(16) as u32)
}
pub(super) struct DirectAttn {
    pipe: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    grid: (u32, u32),
}
impl DirectAttn {
    pub(super) fn new(b: &Block<'_>) -> Option<Self> {
        let a = &b.attn;
        if a.seq > 128 || a.d > 64 {
            return None;
        }
        let dev = b.gpu.device();
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("resident-direct-attn"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_attn.wgsl").into()),
        });
        let entry = "direct_attn_forward";
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some(entry),
            layout: None,
            module: &shader,
            entry_point: Some(entry),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout = pipe.get_bind_group_layout(0);
        let params = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("direct-attn-p"),
            contents: bytemuck::bytes_of(&Params {
                bh: a.bh as u32,
                seq: a.seq as u32,
                d: a.d as u32,
                causal: a.causal as u32,
                pad0: 0,
                pad1: 0,
                pad2: 0,
                pad3: 0,
                scale: a.scale,
                pad4: 0.0,
                pad5: 0.0,
                pad6: 0.0,
            }),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let bufs = [
            &params,
            &b.attn.q,
            &b.attn.k,
            &b.attn.v,
            b.proj[3].fwd.b_buffer(),
        ];
        let entries: Vec<_> = bufs
            .into_iter()
            .enumerate()
            .map(|(i, buf)| wgpu::BindGroupEntry {
                binding: i as u32,
                resource: buf.as_entire_binding(),
            })
            .collect();
        let bind = dev.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some(entry),
            layout: &layout,
            entries: &entries,
        });
        Some(Self {
            pipe,
            bind,
            grid: attn_grid(a.seq, a.bh),
        })
    }
    pub(super) fn encode(&self, enc: &mut CommandEncoder) -> bool {
        let mut pass = enc.begin_compute_pass(&Default::default());
        self.encode_in(&mut pass);
        true
    }
    pub(super) fn encode_in(&self, pass: &mut wgpu::ComputePass<'_>) {
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.grid.0, self.grid.1, 1);
    }
}
#[cfg(test)]
#[path = "direct/tests.rs"]
mod tests;
