//! W3 投影 split-K：64×32 GEMM 沿 K 切最多 4 路填满 SM，再把部分和归约并融合 scale+残差。

use crate::bench::{storage, storage_with, uniform};
use crate::block::Block;
use wgpu::util::DeviceExt;
use wgpu::{BindGroup, Buffer, ComputePipeline};

pub(super) struct W3Split {
    split_pipe: ComputePipeline,
    reduce_pipe: ComputePipeline,
    split_bind: BindGroup,
    reduce_bind: BindGroup,
    split_grid: (u32, u32, u32),
    reduce_grid: u32,
    _part: Buffer,
}

impl W3Split {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let plan = &b.proj[5].fwd;
        let (m, n, k) = plan.shape();
        if !m.is_multiple_of(4) || !k.is_multiple_of(32) || n == 0 || m == 0 {
            return None;
        }
        let words = k / 32;
        if words < 2 {
            return None;
        }
        let splits = words.min(4);
        let chunk = words.div_ceil(splits);
        let dev = b.gpu.device();
        let entries = [
            uniform(0),
            storage(1),
            storage(2),
            storage(3),
            storage_with(4, false),
        ];
        let layout = dev.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("w3-split"),
            entries: &entries,
        });
        let pipe_layout = dev.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("w3-split"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let make_pipe = |label: &str, src: &str, entry: &str| {
            let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
                label: Some(label),
                source: wgpu::ShaderSource::Wgsl(src.into()),
            });
            dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(label),
                layout: Some(&pipe_layout),
                module: &shader,
                entry_point: Some(entry),
                compilation_options: Default::default(),
                cache: None,
            })
        };
        let split_pipe = make_pipe(
            "w3-split",
            include_str!("../resident_w3_split.wgsl"),
            "main_w3s",
        );
        let reduce_pipe = make_pipe(
            "w3-reduce",
            include_str!("../resident_w3_reduce.wgsl"),
            "main_w3r",
        );
        let params = [
            m as u32,
            n as u32,
            k as u32,
            words as u32,
            chunk as u32,
            splits as u32,
            0,
            0,
        ];
        let prm = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("w3-split-params"),
            contents: bytemuck::cast_slice(&params),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let part = dev.create_buffer(&wgpu::BufferDescriptor {
            label: Some("w3-split-part"),
            size: splits as u64 * n as u64 * m as u64 * 4,
            usage: wgpu::BufferUsages::STORAGE,
            mapped_at_creation: false,
        });
        let (ap, an) = plan.weight_buffers();
        let bind = |bufs: [&Buffer; 5]| {
            let entries: [_; 5] = std::array::from_fn(|i| wgpu::BindGroupEntry {
                binding: i as u32,
                resource: bufs[i].as_entire_binding(),
            });
            dev.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("w3-split"),
                layout: &layout,
                entries: &entries,
            })
        };
        let split_bind = bind([&prm, ap, an, plan.b_buffer(), &part]);
        let reduce_bind = bind([&prm, &part, &scales[5], &b.ln2.x, &b.ln1.x]);
        let total = (n * (m / 4)) as u32;
        Some(Self {
            split_pipe,
            reduce_pipe,
            split_bind,
            reduce_bind,
            split_grid: (
                (n as u32).div_ceil(32),
                (m as u32).div_ceil(64),
                splits as u32,
            ),
            reduce_grid: total.div_ceil(256),
            _part: part,
        })
    }

    pub(super) fn encode_in(&self, pass: &mut wgpu::ComputePass<'_>) {
        pass.set_pipeline(&self.split_pipe);
        pass.set_bind_group(0, &self.split_bind, &[]);
        pass.dispatch_workgroups(self.split_grid.0, self.split_grid.1, self.split_grid.2);
        pass.set_pipeline(&self.reduce_pipe);
        pass.set_bind_group(0, &self.reduce_bind, &[]);
        pass.dispatch_workgroups(self.reduce_grid, 1, 1);
    }
}
