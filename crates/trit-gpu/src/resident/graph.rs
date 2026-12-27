//! 常驻前向图的设备桥接内核：QKV 合并布局变换与余下四步 residual/head bridge。
//!
//! `steps[i]` 同时持有写 `saved` 与丢弃 `saved` 两份绑定；推理（不读 tape）走后者，
//! 避免为不用的中间量付出显存带宽。

#[path = "direct.rs"]
mod direct;
#[path = "ln2.rs"]
mod ln2;
#[path = "qkv.rs"]
mod qkv;
use crate::block::{Block, Cfg, Params, ProjW};
use direct::DirectAttn;
use ln2::FusedLn2;
use qkv::Qkv;
use std::cell::{OnceCell, RefCell};
use wgpu::{Buffer, CommandEncoder, util::DeviceExt};

pub(crate) struct Graph {
    pipe: wgpu::ComputePipeline,
    qkv: Qkv,
    steps: [(wgpu::BindGroup, wgpu::BindGroup, u32); 4],
    direct: Option<DirectAttn>,
    ln2: Option<FusedLn2>,
    scales: Vec<Buffer>,
    cached: RefCell<Vec<Vec<f32>>>,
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
        let qkv = Qkv::new(b, &scales);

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
        let direct = DirectAttn::new(b);
        let ln2 = FusedLn2::new(b, &scales);
        Self {
            pipe,
            qkv,
            steps,
            direct,
            ln2,
            scales,
            cached: RefCell::new((0..10).map(|_| Vec::new()).collect()),
            full: OnceCell::new(),
        }
    }

    pub(super) fn scales(&self) -> &[Buffer] {
        &self.scales
    }

    pub(super) fn sync(
        &self,
        queue: &wgpu::Queue,
        b: &Block<'_>,
        weights: [&ProjW; 6],
        p: &Params,
        x: &[f32],
    ) {
        queue.write_buffer(&b.ln1.x, 0, bytemuck::cast_slice(x));
        let mut cache = self.cached.borrow_mut();
        for (i, w) in weights.iter().enumerate() {
            if cache[i].as_slice() != w.s.as_slice() {
                queue.write_buffer(&self.scales[i], 0, bytemuck::cast_slice(&w.s));
                cache[i].clone_from(&w.s);
            }
        }
        let lns: [(&wgpu::Buffer, &[f32]); 4] = [
            (&b.ln1.gain, &p.gain1),
            (&b.ln1.bias, &p.bias1),
            (&b.ln2.gain, &p.gain2),
            (&b.ln2.bias, &p.bias2),
        ];
        for (i, (buf, vals)) in lns.into_iter().enumerate() {
            let slot = &mut cache[6 + i];
            if slot.as_slice() != vals {
                queue.write_buffer(buf, 0, bytemuck::cast_slice(vals));
                *slot = vals.to_vec();
            }
        }
    }

    pub(super) fn invalidate(&self) {
        for slot in self.cached.borrow_mut().iter_mut() {
            slot.clear();
        }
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
        self.qkv.run(enc);
    }

    pub(super) fn run_direct_attn(&self, enc: &mut CommandEncoder) -> bool {
        self.direct.as_ref().is_some_and(|d| d.encode(enc))
    }

    pub(super) fn run_ln2(&self, enc: &mut CommandEncoder) -> bool {
        self.ln2.as_ref().is_some_and(|l| l.encode(enc))
    }
}
