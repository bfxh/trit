//! Q/K/V 投影输出的头主序打包：三份 `[d][t]` 按行 scale 缩放后写成 `[head][t][dh]`。

use crate::block::{Block, Cfg};
use wgpu::{Buffer, CommandEncoder, util::DeviceExt};

pub(super) struct Qkv {
    pipe: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    groups: u32,
}

impl Qkv {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Self {
        let dev = b.gpu.device();
        let Cfg {
            tokens: t,
            d_model: d,
            ..
        } = b.cfg;
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("qkv-bridge"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_qkv.wgsl").into()),
        });
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("qkv-bridge"),
            layout: None,
            module: &shader,
            entry_point: Some("qkv"),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout = pipe.get_bind_group_layout(0);
        let shape = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("qkv-shape"),
            contents: bytemuck::cast_slice(&[t as u32, d as u32, b.cfg.dh() as u32, 0]),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let bufs: [&Buffer; 10] = [
            &shape,
            b.proj[0].fwd.out_buffer(),
            b.proj[1].fwd.out_buffer(),
            b.proj[2].fwd.out_buffer(),
            &b.attn.q,
            &b.attn.k,
            &b.attn.v,
            &scales[0],
            &scales[1],
            &scales[2],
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
            label: Some("qkv-bridge"),
            layout: &layout,
            entries: &entries,
        });
        Self {
            pipe,
            bind,
            groups: ((3 * t * d) as u32).div_ceil(128),
        }
    }

    pub(super) fn run(&self, enc: &mut CommandEncoder) {
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.groups, 1, 1);
    }
}
