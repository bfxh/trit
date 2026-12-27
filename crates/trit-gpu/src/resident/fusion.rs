//! 推理融合调度：Q/K/V 投影 epilogue 直写 heads 布局并共享 LN1 激活缓冲；
//! 统一决定各投影走融合写回还是普通 64×32 三值 GEMM。

use crate::bench::{storage, storage_with, uniform};
use crate::block::Block;
use crate::matmul_wf32_plan::Wf32Plan;
use wgpu::util::DeviceExt;
use wgpu::{BindGroup, Buffer, CommandEncoder};

pub(super) struct QkvEpi {
    pipe: wgpu::ComputePipeline,
    binds: [BindGroup; 3],
    grid: (u32, u32, u32),
}

impl QkvEpi {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let d = b.cfg.d_model;
        let t = b.cfg.tokens;
        let dh = b.cfg.dh();
        if !d.is_multiple_of(4) || !dh.is_multiple_of(4) {
            return None;
        }
        let dev = b.gpu.device();
        let layout = dev.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("wf32-qkv-epi"),
            entries: &[
                storage(0),
                storage(1),
                storage(2),
                storage_with(3, false),
                uniform(4),
                storage(5),
            ],
        });
        let pipe_layout = dev.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("wf32-qkv-epi"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("wf32-qkv-epi"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_qkv_epilogue.wgsl").into()),
        });
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("wf32-qkv-epi"),
            layout: Some(&pipe_layout),
            module: &shader,
            entry_point: Some("main_qkv"),
            compilation_options: Default::default(),
            cache: None,
        });
        let make = |plan: &Wf32Plan<'_>, bsrc: &Buffer, dst: &Buffer, scale: &Buffer| {
            let (ap, an) = plan.weight_buffers();
            let (m, n, k) = plan.shape();
            let params = [
                m as u32,
                n as u32,
                k as u32,
                k.div_ceil(32) as u32,
                dh as u32,
                0,
                0,
                0,
            ];
            let prm = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("wf32-qkv-epi-params"),
                contents: bytemuck::cast_slice(&params),
                usage: wgpu::BufferUsages::UNIFORM,
            });
            let bufs: [&Buffer; 6] = [ap, an, bsrc, dst, &prm, scale];
            let entries: [_; 6] = std::array::from_fn(|i| wgpu::BindGroupEntry {
                binding: i as u32,
                resource: bufs[i].as_entire_binding(),
            });
            dev.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("wf32-qkv-epi"),
                layout: &layout,
                entries: &entries,
            })
        };
        let bsrc = b.proj[0].fwd.b_buffer();
        let binds = [
            make(&b.proj[0].fwd, bsrc, &b.attn.q, &scales[0]),
            make(&b.proj[1].fwd, bsrc, &b.attn.k, &scales[1]),
            make(&b.proj[2].fwd, bsrc, &b.attn.v, &scales[2]),
        ];
        Some(Self {
            pipe,
            binds,
            grid: ((t as u32).div_ceil(32), (d as u32).div_ceil(64), 1),
        })
    }

    pub(super) fn encode_in(&self, pass: &mut wgpu::ComputePass<'_>) {
        pass.set_pipeline(&self.pipe);
        for bind in &self.binds {
            pass.set_bind_group(0, bind, &[]);
            pass.dispatch_workgroups(self.grid.0, self.grid.1, self.grid.2);
        }
    }
}
impl super::Graph {
    pub(in crate::block::resident) fn encode_project(
        &self,
        enc: &mut CommandEncoder,
        i: usize,
        plan: &Wf32Plan<'_>,
        tape: bool,
    ) {
        let fused = !tape
            && if i < 3 {
                self.qkv_epi.is_some()
            } else {
                self.epi.as_ref().is_some_and(|e| e.encode(enc, i))
            };
        if !fused {
            plan.encode_tiled64x32(enc, &self.gemm);
        }
    }

    pub(in crate::block::resident) fn copy_qkv_acts(
        &self,
        enc: &mut CommandEncoder,
        plans: &[&Wf32Plan<'_>],
        tape: bool,
    ) {
        if tape || self.qkv_epi.is_none() {
            let src = plans[0].b_buffer();
            for dest in &plans[1..3] {
                enc.copy_buffer_to_buffer(src, 0, dest.b_buffer(), 0, src.size());
            }
        }
    }
    pub(in crate::block::resident) fn run_qkv(&self, enc: &mut CommandEncoder, tape: bool) {
        if tape || self.qkv_epi.is_none() {
            self.qkv.run(enc);
        } else if let Some(e) = &self.qkv_epi {
            let mut pass = enc.begin_compute_pass(&Default::default());
            e.encode_in(&mut pass);
            if let Some(d) = &self.direct {
                d.encode_in(&mut pass);
            }
        }
    }
    pub(in crate::block::resident) fn run_tail(
        &self,
        enc: &mut CommandEncoder,
        i: usize,
        tape: bool,
    ) {
        if tape || self.epi.is_none() {
            self.run(enc, i, tape);
        }
    }
}
