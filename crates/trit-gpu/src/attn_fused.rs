//! Attention 融合内核（`score_softmax` / `out_from_p` / `softmax_out`）的 Host 侧封装。
//! 布局与 [`crate::attn_core::AttnCore`] 一致（`q/k/v/o: [bh][seq][d]`，`p/s: [bh][seq][seq]`），
//! `seq ≤ 1024`；`seq ≤ 128 && d ≤ 64` 的 `ScoreSoftmaxOut` 走分块快路径（`tiled.rs`）。
//! 两种融合组合：`ScoreSoftmaxOut`（2 派发，不写中间 `S`）与 `ScoresSoftmaxOut`（给定原始 `S`）。

use crate::matmul_wf32::Wf32Gpu;

mod shared;
mod tiled;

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
    tiled: Option<tiled::TiledKernels>,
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
        Self::assemble(gpu, cfg, None)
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
                if let Some(t) = &self.tiled {
                    t.encode(&mut pass);
                } else {
                    pass.set_pipeline(&self.k_score_softmax.pipeline);
                    pass.set_bind_group(0, &self.k_score_softmax.bind, &[]);
                    pass.dispatch_workgroups(rows, 1, 1);
                    pass.set_pipeline(&self.k_out_from_p.pipeline);
                    pass.set_bind_group(0, &self.k_out_from_p.bind, &[]);
                    pass.dispatch_workgroups(rows, 1, 1);
                }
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
