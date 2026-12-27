//! Attention 融合内核（`score_softmax` / `out_from_p` / `softmax_out`）的 Host 侧封装。
//!
//! 布局与 [`crate::attn_core::AttnCore`] 完全一致（`q/k/v/o: [bh][seq][d]`，
//! `p/s: [bh][seq][seq]`，可带 stride），可直接与 `AttnCore::forward` 对拍。
//! 限制 `seq ≤ 1024`（workgroup 共享内存定长），超限 panic。
//!
//! 两种融合组合：
//! - [`FusedForward::ScoreSoftmaxOut`]：`score_softmax` → `out_from_p`，2 个派发替代原 3 个，
//!   且完全不写中间 `S`；
//! - [`FusedForward::ScoresSoftmaxOut`]：给定原始 `S`（`set_scores`），单派发 `softmax_out`
//!   直接得 `O`，替代 `softmax + out`。

use std::borrow::Cow;

use crate::matmul_wf32::Wf32Gpu;

/// 共享内存行缓冲上限。
pub const FUSED_MAX_SEQ: usize = 1024;

/// 融合 attention 的形状/布局配置（与 `AttnCore` 对齐）。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FusedAttnConfig {
    pub bh: usize,
    pub seq: usize,
    pub d: usize,
    pub causal: bool,
    pub row_stride: usize,
    pub bh_stride: usize,
    pub scale: f32,
}

impl FusedAttnConfig {
    /// 紧凑布局、`scale = 1/√d`、无因果遮罩（与 `AttnCore::new` 默认一致）。
    pub fn compact(bh: usize, seq: usize, d: usize) -> Self {
        Self {
            bh,
            seq,
            d,
            causal: false,
            row_stride: d,
            bh_stride: seq * d,
            scale: 1.0 / (d as f32).sqrt(),
        }
    }

    pub fn with_causal(mut self, causal: bool) -> Self {
        self.causal = causal;
        self
    }

    pub fn with_scale(mut self, scale: f32) -> Self {
        self.scale = scale;
        self
    }
}

/// 融合前向的两种组合。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FusedForward {
    /// `score_softmax` → `out_from_p`（2 派发，返回 `(p, o)`）。
    ScoreSoftmaxOut,
    /// `softmax_out`（1 派发，读 `set_scores` 灌入的原始 S，返回 `(p_old, o)`）。
    ScoresSoftmaxOut,
}

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Params {
    bh: u32,
    seq: u32,
    d: u32,
    causal: u32,
    row_stride: u32,
    bh_stride: u32,
    pad0: u32,
    pad1: u32,
    scale: f32,
    pad2: f32,
    pad3: f32,
    pad4: f32,
}

fn storage_entry(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Storage { read_only },
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

fn uniform_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Uniform,
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

struct Kernel {
    pipeline: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
}

/// 融合 attention 的常驻计划。
pub struct FusedAttn<'g> {
    gpu: &'g Wf32Gpu,
    cfg: FusedAttnConfig,
    k_score_softmax: Kernel,
    k_out_from_p: Kernel,
    k_softmax_out: Kernel,
    q: wgpu::Buffer,
    k: wgpu::Buffer,
    v: wgpu::Buffer,
    p: wgpu::Buffer,
    o: wgpu::Buffer,
    s: wgpu::Buffer,
    staging_p: wgpu::Buffer,
    staging_o: wgpu::Buffer,
}

impl<'g> FusedAttn<'g> {
    pub fn new(gpu: &'g Wf32Gpu, cfg: FusedAttnConfig) -> Self {
        assert!(
            cfg.bh > 0 && cfg.seq > 0 && cfg.d > 0,
            "FusedAttn 维度必须 > 0"
        );
        assert!(
            cfg.seq <= FUSED_MAX_SEQ,
            "FusedAttn 要求 seq ≤ {FUSED_MAX_SEQ}"
        );
        assert!(cfg.row_stride >= cfg.d, "row_stride 不能小于 d");
        assert!(
            cfg.bh_stride >= cfg.seq * cfg.row_stride,
            "bh_stride 不能重叠"
        );
        let device = &gpu.device;
        let queue = &gpu.queue;
        let big = (cfg.bh - 1) * cfg.bh_stride + (cfg.seq - 1) * cfg.row_stride + cfg.d;
        let n2 = cfg.bh * cfg.seq * cfg.seq;
        let us = wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_SRC
            | wgpu::BufferUsages::COPY_DST;
        let mk = |label: &str, len: usize, usage: wgpu::BufferUsages| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: ((len * 4).max(4)) as u64,
                usage,
                mapped_at_creation: false,
            })
        };
        let q = mk("fa-q", big, us);
        let k = mk("fa-k", big, us);
        let v = mk("fa-v", big, us);
        let p = mk("fa-p", n2, us);
        let o = mk("fa-o", big, us);
        let s = mk("fa-s", n2, us);
        let read = wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST;
        let staging_p = mk("fa-stage-p", n2, read);
        let staging_o = mk("fa-stage-o", big, read);
        let params = mk(
            "fa-params",
            12,
            wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        );
        let pv = Params {
            bh: cfg.bh as u32,
            seq: cfg.seq as u32,
            d: cfg.d as u32,
            causal: u32::from(cfg.causal),
            row_stride: cfg.row_stride as u32,
            bh_stride: cfg.bh_stride as u32,
            pad0: 0,
            pad1: 0,
            scale: cfg.scale,
            pad2: 0.0,
            pad3: 0.0,
            pad4: 0.0,
        };
        queue.write_buffer(&params, 0, bytemuck::bytes_of(&pv));

        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("attn-fused"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("attn_fused.wgsl"))),
        });
        let kernel =
            |name: &str, entries: &[wgpu::BindGroupLayoutEntry], res: &[(u32, &wgpu::Buffer)]| {
                let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
                    label: Some(name),
                    entries,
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
                let bg_entries: Vec<wgpu::BindGroupEntry<'_>> = res
                    .iter()
                    .map(|(b, buf)| wgpu::BindGroupEntry {
                        binding: *b,
                        resource: buf.as_entire_binding(),
                    })
                    .collect();
                let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some(name),
                    layout: &bgl,
                    entries: &bg_entries,
                });
                Kernel { pipeline, bind }
            };
        let k_score_softmax = kernel(
            "score_softmax",
            &[
                uniform_entry(0),
                storage_entry(1, true),
                storage_entry(2, true),
                storage_entry(4, false),
            ],
            &[(0, &params), (1, &q), (2, &k), (4, &p)],
        );
        let k_out_from_p = kernel(
            "out_from_p",
            &[
                uniform_entry(0),
                storage_entry(3, true),
                storage_entry(4, false),
                storage_entry(5, false),
            ],
            &[(0, &params), (3, &v), (4, &p), (5, &o)],
        );
        let k_softmax_out = kernel(
            "softmax_out",
            &[
                uniform_entry(0),
                storage_entry(3, true),
                storage_entry(5, false),
                storage_entry(6, false),
            ],
            &[(0, &params), (3, &v), (5, &o), (6, &s)],
        );
        Self {
            gpu,
            cfg,
            k_score_softmax,
            k_out_from_p,
            k_softmax_out,
            q,
            k,
            v,
            p,
            o,
            s,
            staging_p,
            staging_o,
        }
    }

    pub fn config(&self) -> FusedAttnConfig {
        self.cfg
    }

    fn big(&self) -> usize {
        (self.cfg.bh - 1) * self.cfg.bh_stride
            + (self.cfg.seq - 1) * self.cfg.row_stride
            + self.cfg.d
    }

    fn n2(&self) -> usize {
        self.cfg.bh * self.cfg.seq * self.cfg.seq
    }

    /// 上传 q/k/v（长度 = 按 stride 展开后的元素数）。
    pub fn upload_qkv(&self, q: &[f32], k: &[f32], v: &[f32]) {
        assert_eq!(q.len(), self.big(), "q 长度");
        assert_eq!(k.len(), self.big(), "k 长度");
        assert_eq!(v.len(), self.big(), "v 长度");
        let queue = &self.gpu.queue;
        queue.write_buffer(&self.q, 0, bytemuck::cast_slice(q));
        queue.write_buffer(&self.k, 0, bytemuck::cast_slice(k));
        queue.write_buffer(&self.v, 0, bytemuck::cast_slice(v));
    }

    /// 上传原始 scores `S`（`[bh][seq][seq]`），给 `ScoresSoftmaxOut` 用。
    pub fn set_scores(&self, s: &[f32]) {
        assert_eq!(s.len(), self.n2(), "s 长度");
        self.gpu
            .queue
            .write_buffer(&self.s, 0, bytemuck::cast_slice(s));
    }

    /// 把融合派发写进 encoder。
    pub fn encode(&self, encoder: &mut wgpu::CommandEncoder, mode: FusedForward) {
        let rows = (self.cfg.bh * self.cfg.seq) as u32;
        let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        match mode {
            FusedForward::ScoreSoftmaxOut => {
                pass.set_pipeline(&self.k_score_softmax.pipeline);
                pass.set_bind_group(0, &self.k_score_softmax.bind, &[]);
                pass.dispatch_workgroups(rows, 1, 1);
                pass.set_pipeline(&self.k_out_from_p.pipeline);
                pass.set_bind_group(0, &self.k_out_from_p.bind, &[]);
                pass.dispatch_workgroups(rows, 1, 1);
            }
            FusedForward::ScoresSoftmaxOut => {
                pass.set_pipeline(&self.k_softmax_out.pipeline);
                pass.set_bind_group(0, &self.k_softmax_out.bind, &[]);
                pass.dispatch_workgroups(rows, 1, 1);
            }
        }
    }

    fn copy_out(&self, encoder: &mut wgpu::CommandEncoder) {
        encoder.copy_buffer_to_buffer(&self.p, 0, &self.staging_p, 0, (self.n2() * 4) as u64);
        encoder.copy_buffer_to_buffer(&self.o, 0, &self.staging_o, 0, (self.big() * 4) as u64);
    }

    /// 等 GPU 完成并读回 `(p, o)`（`[bh][seq][seq]` 与按 stride 展开的 `o`）。
    pub fn run(&self, mode: FusedForward) -> (Vec<f32>, Vec<f32>) {
        let mut encoder = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut encoder, mode);
        self.copy_out(&mut encoder);
        self.gpu.queue.submit([encoder.finish()]);
        self.staging_p
            .slice(..)
            .map_async(wgpu::MapMode::Read, |_| {});
        self.staging_o
            .slice(..)
            .map_async(wgpu::MapMode::Read, |_| {});
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll fused attn");
        let p = {
            let view = self.staging_p.slice(..).get_mapped_range().expect("map p");
            view.to_vec()
        };
        self.staging_p.unmap();
        let o = {
            let view = self.staging_o.slice(..).get_mapped_range().expect("map o");
            view.to_vec()
        };
        self.staging_o.unmap();
        let f = |data: Vec<u8>| -> Vec<f32> {
            data.as_chunks::<4>()
                .0
                .iter()
                .map(|c| f32::from_le_bytes(*c))
                .collect()
        };
        (f(p), f(o))
    }
}
