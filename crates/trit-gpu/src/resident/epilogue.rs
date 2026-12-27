//! 推理融合 epilogue：W1 写回直接 ReLU+scale 成 W3 激活，W3 写回直接 scale+残差成输出。

use crate::bench::{storage, storage_with, uniform};
use crate::block::{Block, Cfg};
use crate::matmul_wf32_plan::Wf32Plan;
use wgpu::util::DeviceExt;
use wgpu::{BindGroup, Buffer, CommandEncoder};

pub(super) struct Epilogue {
    pipe: wgpu::ComputePipeline,
    binds: [BindGroup; 2],
    groups: [(u32, u32, u32); 2],
}

impl Epilogue {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            ..
        } = b.cfg;
        if !f.is_multiple_of(32) || !d.is_multiple_of(4) {
            return None;
        }
        let dev = b.gpu.device();
        let layout = dev.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("wf32-epilogue"),
            entries: &[
                storage(0),
                storage(1),
                storage(2),
                storage_with(3, false),
                uniform(4),
                storage(5),
                storage(6),
            ],
        });
        let pipe_layout = dev.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("wf32-epilogue"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("wf32-epilogue"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_epilogue.wgsl").into()),
        });
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("wf32-epilogue"),
            layout: Some(&pipe_layout),
            module: &shader,
            entry_point: Some("main_epi"),
            compilation_options: Default::default(),
            cache: None,
        });
        let make = |plan: &Wf32Plan<'_>,
                    dst: &Buffer,
                    scale: &Buffer,
                    skip: &Buffer,
                    mode: u32,
                    pitch: u32| {
            let (ap, an) = plan.weight_buffers();
            let (m, n, k) = plan.shape();
            let params = [
                m as u32,
                n as u32,
                k as u32,
                k.div_ceil(32) as u32,
                mode,
                pitch,
                0,
                0,
            ];
            let prm = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("wf32-epilogue-params"),
                contents: bytemuck::cast_slice(&params),
                usage: wgpu::BufferUsages::UNIFORM,
            });
            let bufs: [&Buffer; 7] = [ap, an, plan.b_buffer(), dst, &prm, scale, skip];
            let entries: [_; 7] = std::array::from_fn(|i| wgpu::BindGroupEntry {
                binding: i as u32,
                resource: bufs[i].as_entire_binding(),
            });
            dev.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("wf32-epilogue"),
                layout: &layout,
                entries: &entries,
            })
        };
        let w3 = &b.proj[5].fwd;
        let relu = make(
            &b.proj[4].fwd,
            w3.b_buffer(),
            &scales[4],
            &b.ln2.x,
            1,
            f as u32,
        );
        let resid = make(w3, &b.ln1.x, &scales[5], &b.ln2.x, 2, d as u32);
        let gx = ((t as u32).div_ceil(32), (f as u32).div_ceil(64), 1);
        let gy = ((t as u32).div_ceil(32), (d as u32).div_ceil(64), 1);
        Some(Self {
            pipe,
            binds: [relu, resid],
            groups: [gx, gy],
        })
    }

    pub(super) fn encode(&self, enc: &mut CommandEncoder, i: usize) -> bool {
        let Some(k) = i.checked_sub(4).filter(|&k| k < 2) else {
            return false;
        };
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.binds[k], &[]);
        let g = self.groups[k];
        pass.dispatch_workgroups(g.0, g.1, g.2);
        true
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
        if tape || !self.epi.as_ref().is_some_and(|e| e.encode(enc, i)) {
            plan.encode_tiled64x32(enc, &self.gemm);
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
