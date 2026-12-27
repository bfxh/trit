//! 推理专用融合 LN2：O 投影输出 + 残差 + 行 scale 直接归一化到 w1 激活缓冲。
use crate::block::Block;
use wgpu::util::DeviceExt;
use wgpu::{Buffer, CommandEncoder};
#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Params {
    rows: u32,
    d: u32,
    kpad: u32,
    pad0: u32,
    eps: f32,
    p1: f32,
    p2: f32,
    p3: f32,
}
pub(super) struct FusedLn2 {
    pipe: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    rows: u32,
}
impl FusedLn2 {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let (rows, d) = (b.cfg.tokens, b.cfg.d_model);
        if d > 1024 {
            return None;
        }
        let dev = b.gpu.device();
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("resident-ln2"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_ln2.wgsl").into()),
        });
        let entry = "ln2_fused";
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some(entry),
            layout: None,
            module: &shader,
            entry_point: Some(entry),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout = pipe.get_bind_group_layout(0);
        let kpad = d.div_ceil(32) * 32;
        let params = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("ln2-p"),
            contents: bytemuck::bytes_of(&Params {
                rows: rows as u32,
                d: d as u32,
                kpad: kpad as u32,
                pad0: 0,
                eps: 1e-5,
                p1: 0.0,
                p2: 0.0,
                p3: 0.0,
            }),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let bufs: [&Buffer; 8] = [
            &params,
            b.proj[3].fwd.out_buffer(),
            &b.ln1.x,
            &b.ln2.gain,
            &b.ln2.bias,
            &scales[3],
            b.proj[4].fwd.b_buffer(),
            &b.ln2.x,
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
            rows: rows as u32,
        })
    }

    pub(super) fn encode(&self, enc: &mut CommandEncoder) -> bool {
        let mut pass = enc.begin_compute_pass(&Default::default());
        self.encode_in(&mut pass)
    }

    pub(super) fn encode_in(&self, pass: &mut wgpu::ComputePass<'_>) -> bool {
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.rows, 1, 1);
        true
    }
}
