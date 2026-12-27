//! 单派发分块融合 attention 前向（`attn_fused_tiled.wgsl`）的 Host 侧绑定。
//!
//! 只在 `seq <= 128` 且 `d <= 64` 时启用；其余形状返回 `None` 走原
//! `score_softmax` / `out_from_p` 回退。同一组 `q/k/v/p/o` 缓冲与 `Params` 复用。

use std::borrow::Cow;

use super::{FusedAttnConfig, Kernel, storage_entry, uniform_entry};
use crate::matmul_wf32::Wf32Gpu;

pub(super) struct TiledKernels {
    forward: Kernel,
    row_blocks: u32,
    heads: u32,
}

impl TiledKernels {
    pub(super) fn new(
        gpu: &Wf32Gpu,
        cfg: FusedAttnConfig,
        params: &wgpu::Buffer,
        bufs: [&wgpu::Buffer; 5],
    ) -> Option<Self> {
        let [q, k, v, p, o] = bufs;
        if cfg.seq > 128 || cfg.d > 64 {
            return None;
        }
        let device = &gpu.device;
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("attn-fused-tiled"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!(
                "../attn_fused_tiled.wgsl"
            ))),
        });
        let name = "tiled_attn_forward";
        let entries = [
            uniform_entry(0),
            storage_entry(1, true),
            storage_entry(2, true),
            storage_entry(3, true),
            storage_entry(4, false),
            storage_entry(5, false),
        ];
        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some(name),
            entries: &entries,
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some(name),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some(name),
            layout: Some(&layout),
            module: &module,
            entry_point: Some(name),
            compilation_options: Default::default(),
            cache: None,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some(name),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: params.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: q.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: k.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: v.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: p.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: o.as_entire_binding(),
                },
            ],
        });
        Some(Self {
            forward: Kernel { pipeline, bind },
            row_blocks: (cfg.seq as u32).div_ceil(8),
            heads: cfg.bh as u32,
        })
    }

    pub(super) fn encode(&self, pass: &mut wgpu::ComputePass<'_>) {
        pass.set_pipeline(&self.forward.pipeline);
        pass.set_bind_group(0, &self.forward.bind, &[]);
        pass.dispatch_workgroups(self.row_blocks, self.heads, 1);
    }
}
