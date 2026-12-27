//! 常驻前向图的设备桥接内核：QKV 合并布局变换与余下四步 residual/head bridge。
//!
//! `steps[i]` 同时持有写 `saved` 与丢弃 `saved` 两份绑定；推理（不读 tape）走后者，
//! 避免为不用的中间量付出显存带宽。

use crate::block::{Block, Cfg};
use std::cell::OnceCell;
use wgpu::{Buffer, CommandEncoder, util::DeviceExt};

pub(crate) struct Graph {
    pipe: wgpu::ComputePipeline,
    qkv: (wgpu::ComputePipeline, wgpu::BindGroup, u32),
    steps: [(wgpu::BindGroup, wgpu::BindGroup, u32); 4],
    scales: Vec<Buffer>,
    full: OnceCell<Buffer>,
}

impl Graph {
    pub(super) fn new(b: &Block<'_>) -> Self {
        let dev = b.gpu.device();
        let Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            ..
        } = b.cfg;
        let scales: Vec<_> = b
            .proj
            .iter()
            .map(|s| {
                dev.create_buffer(&wgpu::BufferDescriptor {
                    label: Some("row-scale"),
                    size: (s.shape.0 * 4) as u64,
                    usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
                    mapped_at_creation: false,
                })
            })
            .collect();
        let qkv_shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("qkv-bridge"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_qkv.wgsl").into()),
        });
        let qkv_pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("qkv-bridge"),
            layout: None,
            module: &qkv_shader,
            entry_point: Some("qkv"),
            compilation_options: Default::default(),
            cache: None,
        });
        let qkv_layout = qkv_pipe.get_bind_group_layout(0);
        let qkv_shape = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("qkv-shape"),
            contents: bytemuck::cast_slice(&[t as u32, d as u32, b.cfg.dh() as u32, 0]),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let q_src = b.proj[0].fwd.out_buffer();
        let k_src = b.proj[1].fwd.out_buffer();
        let v_src = b.proj[2].fwd.out_buffer();
        let qkv_bind = dev.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("qkv-bridge"),
            layout: &qkv_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: qkv_shape.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: q_src.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: k_src.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: v_src.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: b.attn.q.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: b.attn.k.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 6,
                    resource: b.attn.v.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 7,
                    resource: scales[0].as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 8,
                    resource: scales[1].as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 9,
                    resource: scales[2].as_entire_binding(),
                },
            ],
        });

        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("block-bridges"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident.wgsl").into()),
        });
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("bridge"),
            layout: None,
            module: &shader,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout = pipe.get_bind_group_layout(0);
        let saved_dummy = dev.create_buffer(&wgpu::BufferDescriptor {
            label: Some("bridge-no-save"),
            size: 256,
            usage: wgpu::BufferUsages::STORAGE,
            mapped_at_creation: false,
        });
        let make = |op: u32,
                    width: usize,
                    src: &Buffer,
                    dst: &Buffer,
                    scale: &Buffer,
                    skip: &Buffer,
                    save: Option<&Buffer>| {
            let bind = |op: u32| {
                let dims = [t as u32, width as u32, b.cfg.dh() as u32, op];
                let shape = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                    label: Some("block-shape"),
                    contents: bytemuck::cast_slice(&dims),
                    usage: wgpu::BufferUsages::UNIFORM,
                });
                let bufs = [&shape, src, dst, scale, skip, save.unwrap_or(&saved_dummy)];
                let entries: Vec<_> = bufs
                    .into_iter()
                    .enumerate()
                    .map(|(i, buf)| wgpu::BindGroupEntry {
                        binding: i as u32,
                        resource: buf.as_entire_binding(),
                    })
                    .collect();
                dev.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some("bridge"),
                    layout: &layout,
                    entries: &entries,
                })
            };
            let pitch = if op.is_multiple_of(2) {
                width.div_ceil(32) * 32
            } else {
                width
            };
            let save_bind = bind(if save.is_some() { op } else { op | 16 });
            let lean_bind = bind(op | 16);
            (save_bind, lean_bind, (pitch * t).div_ceil(128) as u32)
        };
        let [_, _, _, o, w1, w3] = std::array::from_fn(|i| &b.proj[i]);
        let steps = [
            make(
                2,
                d,
                &b.attn.o,
                o.fwd.b_buffer(),
                &scales[3],
                &b.ln1.x,
                Some(&b.attn.dq),
            ),
            make(
                3,
                d,
                o.fwd.out_buffer(),
                &b.ln2.x,
                &scales[3],
                &b.ln1.x,
                None,
            ),
            make(
                4,
                f,
                w1.fwd.out_buffer(),
                w3.fwd.b_buffer(),
                &scales[4],
                &b.ln2.x,
                Some(w3.bwd.out_buffer()),
            ),
            make(
                3,
                d,
                w3.fwd.out_buffer(),
                &b.ln1.x,
                &scales[5],
                &b.ln2.x,
                Some(&b.attn.dk),
            ),
        ];
        Self {
            pipe,
            qkv: (qkv_pipe, qkv_bind, ((3 * t * d) as u32).div_ceil(128)),
            steps,
            scales,
            full: OnceCell::new(),
        }
    }

    pub(super) fn scales(&self) -> &[Buffer] {
        &self.scales
    }

    pub(super) fn full(&self) -> &OnceCell<Buffer> {
        &self.full
    }

    pub(super) fn run(&self, enc: &mut CommandEncoder, i: usize, tape: bool) {
        let (save, lean, groups) = &self.steps[i];
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, if tape { save } else { lean }, &[]);
        pass.dispatch_workgroups(*groups, 1, 1);
    }

    pub(super) fn run_qkv(&self, enc: &mut CommandEncoder) {
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.qkv.0);
        pass.set_bind_group(0, &self.qkv.1, &[]);
        pass.dispatch_workgroups(self.qkv.2, 1, 1);
    }
}
