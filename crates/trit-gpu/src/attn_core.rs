//! 单头 attention 的核心算子（前向 + 反向），逐步替代 CPU 参考实现。
//!
//! 设计取舍写在 `attn_core.wgsl` 头部：这一版的唯一指标是**数学正确**，
//! 所以每个内核都是"一线程一输出、顺序归约"，不做分块也不做片上重算。
//! 等 transformer block 拼起来、有了真实算术量，再按实测热点改。
//!
//! ## 为什么每个内核单独一套绑定
//!
//! 一开始想用一套 13 个 binding 的布局喂全部内核，结果撞上
//! `max_storage_buffers_per_shader_stage = 8`（wgpu 默认）。改成每个内核只绑
//! 它真正需要的 2–3 个缓冲，既绕开上限，绑定本身也更干净。
//!
//! 内存布局 `[bh][seq][d]`（s/p/dp/ds 为 `[bh][seq][seq]`），与 `matmul_wf32`
//! 的 `[m][n]` 口径无关——attention 这两步的 M/N 都是 seq，先独立于三值矩阵乘。

use bytemuck::{Pod, Zeroable};
use std::borrow::Cow;

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Params {
    bh: u32,
    seq: u32,
    d: u32,
    causal: u32,
    row_stride: u32,
    bh_stride: u32,
    _pad0: u32,
    _pad1: u32,
    scale: f32,
    _pad2: f32,
    _pad3: f32,
    _pad4: f32,
}

const SHADER: &str = include_str!("attn_core.wgsl");

const RO: wgpu::BindingType = wgpu::BindingType::Buffer {
    ty: wgpu::BufferBindingType::Storage { read_only: true },
    has_dynamic_offset: false,
    min_binding_size: None,
};

const RW: wgpu::BindingType = wgpu::BindingType::Buffer {
    ty: wgpu::BufferBindingType::Storage { read_only: false },
    has_dynamic_offset: false,
    min_binding_size: None,
};

const UN: wgpu::BindingType = wgpu::BindingType::Buffer {
    ty: wgpu::BufferBindingType::Uniform,
    has_dynamic_offset: false,
    min_binding_size: None,
};

struct Kernel {
    pipe: wgpu::ComputePipeline,
    bg: wgpu::BindGroup,
    /// 线程数由 dispatch 时给，这里只记 workgroup size。
    wg: usize,
}

pub struct AttnCore<'g> {
    device: &'g wgpu::Device,
    queue: &'g wgpu::Queue,
    bh: usize,
    seq: usize,
    d: usize,
    causal: bool,
    row_stride: usize,
    bh_stride: usize,
    scale: f32,
    k_scores: Kernel,
    k_softmax: Kernel,
    k_out: Kernel,
    k_dp: Kernel,
    k_dv: Kernel,
    k_ds: Kernel,
    k_dq: Kernel,
    k_dk: Kernel,
    params: wgpu::Buffer,
    pub(crate) q: wgpu::Buffer,
    pub(crate) k: wgpu::Buffer,
    pub(crate) v: wgpu::Buffer,
    s: wgpu::Buffer,
    p: wgpu::Buffer,
    pub(crate) o: wgpu::Buffer,
    pub(crate) do_: wgpu::Buffer,
    pub(crate) dq: wgpu::Buffer,
    pub(crate) dk: wgpu::Buffer,
    pub(crate) dv: wgpu::Buffer,
    /// Reusable readback arena shared by forward, debug, and backward reads.
    stage: std::sync::Mutex<Option<wgpu::Buffer>>,
}

impl<'g> AttnCore<'g> {
    /// 紧凑布局（`row_stride = d`、`bh_stride = seq*d`）。
    pub fn new(
        device: &'g wgpu::Device,
        queue: &'g wgpu::Queue,
        bh: usize,
        seq: usize,
        d: usize,
    ) -> Self {
        Self::with_strides(device, queue, bh, seq, d, d, seq * d)
    }

    /// 指定布局步长（元素为单位）。**大缓冲按展开后的长度分配**，所以 stride 只能
    /// 在这里定；`set_strides` 仅允许换成同样放得下的布局。
    pub fn with_strides(
        device: &'g wgpu::Device,
        queue: &'g wgpu::Queue,
        bh: usize,
        seq: usize,
        d: usize,
        row_stride: usize,
        bh_stride: usize,
    ) -> Self {
        assert!(row_stride >= d, "row_stride 不能小于头维度");
        assert!(bh_stride >= seq * row_stride, "bh_stride 不能重叠到下一块");
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("attn-core"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(SHADER)),
        });

        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("attn-p"),
            size: 48,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });

        let us = wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_SRC
            | wgpu::BufferUsages::COPY_DST;
        let mk = |label: &str, len: usize| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: (len * 4) as u64,
                usage: us,
                mapped_at_creation: false,
            })
        };
        let n2 = bh * seq * seq;
        // 大缓冲按 stride 展开后的长度分配，空隙也要占位。
        let big = (bh - 1) * bh_stride + (seq - 1) * row_stride + d;
        let s = mk("attn-s", n2);
        let p = mk("attn-pb", n2);
        let dp = mk("attn-dpb", n2);
        let ds = mk("attn-dsb", n2);
        let q = mk("attn-q", big);
        let k = mk("attn-k", big);
        let v = mk("attn-v", big);
        let o = mk("attn-o", big);
        let do_ = mk("attn-do", big);
        let dq = mk("attn-dq", big);
        let dk = mk("attn-dk", big);
        let dv = mk("attn-dv", big);
        let stage = std::sync::Mutex::new(None);

        // (入口名, [(binding 号, 类型, 缓冲)])。
        // binding 号必须与 wgsl 里写死的号一致——naga 按入口点收集它真正用到的
        // 全局资源，所以布局里只放这几个、号可以不连续。
        let build = |entry: &str, spec: &[(u32, wgpu::BindingType, &wgpu::Buffer)]| -> Kernel {
            let entries: Vec<wgpu::BindGroupLayoutEntry> = spec
                .iter()
                .map(|(b, ty, _)| wgpu::BindGroupLayoutEntry {
                    binding: *b,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: *ty,
                    count: None,
                })
                .collect();
            let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
                label: Some(entry),
                entries: &entries,
            });
            let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some(entry),
                bind_group_layouts: &[Some(&bgl)],
                immediate_size: 0,
            });
            let pipe = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(entry),
                layout: Some(&layout),
                module: &module,
                entry_point: Some(entry),
                compilation_options: Default::default(),
                cache: None,
            });
            let bg_entries: Vec<wgpu::BindGroupEntry> = spec
                .iter()
                .map(|(b, _, buf)| wgpu::BindGroupEntry {
                    binding: *b,
                    resource: buf.as_entire_binding(),
                })
                .collect();
            let bg = device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some(entry),
                layout: &bgl,
                entries: &bg_entries,
            });
            Kernel { pipe, bg, wg: 64 }
        };

        let k_scores = build(
            "scores",
            &[(0, UN, &params), (1, RO, &q), (2, RO, &k), (4, RW, &s)],
        );
        let mut k_softmax = build("softmax", &[(0, UN, &params), (4, RW, &s), (5, RW, &p)]);
        k_softmax.wg = 32;
        let k_out = build(
            "out",
            &[(0, UN, &params), (3, RO, &v), (5, RW, &p), (6, RW, &o)],
        );
        let k_dp = build(
            "dp",
            &[(0, UN, &params), (3, RO, &v), (7, RO, &do_), (11, RW, &dp)],
        );
        let k_dv = build(
            "dv",
            &[(0, UN, &params), (5, RW, &p), (7, RO, &do_), (10, RW, &dv)],
        );
        let mut k_ds = build(
            "ds",
            &[(0, UN, &params), (5, RW, &p), (11, RW, &dp), (12, RW, &ds)],
        );
        k_ds.wg = 32;
        let k_dq = build(
            "dq",
            &[(0, UN, &params), (2, RO, &k), (8, RW, &dq), (12, RW, &ds)],
        );
        let k_dk = build(
            "dk",
            &[(0, UN, &params), (1, RO, &q), (9, RW, &dk), (12, RW, &ds)],
        );

        let core = Self {
            device,
            queue,
            bh,
            seq,
            d,
            causal: false,
            row_stride,
            bh_stride,
            scale: 1.0 / (d as f32).sqrt(),
            k_scores,
            k_softmax,
            k_out,
            k_dp,
            k_dv,
            k_ds,
            k_dq,
            k_dk,
            params,
            q,
            k,
            v,
            s,
            p,
            o,
            do_,
            dq,
            dk,
            dv,
            stage,
        };
        core.write_params();
        core
    }

    pub fn shape(&self) -> (usize, usize, usize) {
        (self.bh, self.seq, self.d)
    }

    fn dispatch(&self, enc: &mut wgpu::CommandEncoder, k: &Kernel, threads: usize) {
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&k.pipe);
        pass.set_bind_group(0, &k.bg, &[]);
        pass.dispatch_workgroups(threads.div_ceil(k.wg) as u32, 1, 1);
    }

    fn read(&self, buf: &wgpu::Buffer, len: usize) -> Vec<f32> {
        // 推理不分配回读区；只有调试读取完整概率矩阵时才扩至 O(T²)。
        let bytes = (len * 4) as u64;
        assert!(bytes <= buf.size());
        let mut pool = self
            .stage
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        if pool.as_ref().is_none_or(|buf| buf.size() < bytes) {
            *pool = Some(self.device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("attn-stage"),
                size: bytes,
                usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            }));
        }
        let stage = pool.as_ref().unwrap();
        let mut enc = self.device.create_command_encoder(&Default::default());
        enc.copy_buffer_to_buffer(buf, 0, stage, 0, bytes);
        enc.map_buffer_on_submit(stage, wgpu::MapMode::Read, ..bytes, |_| {});
        let index = self.queue.submit([enc.finish()]);
        self.device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(index),
                timeout: None,
            })
            .expect("attention poll");
        let data = stage.slice(..bytes).get_mapped_range().expect("map attn");
        let out = bytemuck::cast_slice(&data).to_vec();
        drop(data);
        stage.unmap();
        out
    }

    /// `O = softmax(scale·Q·Kᵀ)·V`。一次 encoder、一次提交、一次同步。
    pub fn forward(&self, q: &[f32], k: &[f32], v: &[f32]) -> Vec<f32> {
        let need = self.min_len();
        assert!(
            q.len() >= need && k.len() >= need && v.len() >= need,
            "输入缓冲小于当前 stride 所需"
        );
        self.queue
            .write_buffer(&self.q, 0, bytemuck::cast_slice(&q[..need]));
        self.queue
            .write_buffer(&self.k, 0, bytemuck::cast_slice(&k[..need]));
        self.queue
            .write_buffer(&self.v, 0, bytemuck::cast_slice(&v[..need]));

        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode_forward(&mut enc);
        self.queue.submit(Some(enc.finish()));
        let raw = self.read(&self.o, self.min_len());
        self.unstride(&raw)
    }

    pub(crate) fn encode_forward(&self, enc: &mut wgpu::CommandEncoder) {
        self.dispatch(enc, &self.k_scores, self.bh * self.seq * self.seq);
        self.dispatch(enc, &self.k_softmax, self.bh * self.seq);
        self.dispatch(enc, &self.k_out, self.bh * self.seq * self.d);
    }

    /// 前向算出的注意力权重（`[bh][seq][seq]`），调试与对拍用。
    pub fn probs(&self) -> Vec<f32> {
        self.read(&self.p, self.bh * self.seq * self.seq)
    }

    /// 前向的中间量 S（softmax 之前），对拍用。
    pub fn scores_raw(&self) -> Vec<f32> {
        self.read(&self.s, self.bh * self.seq * self.seq)
    }

    /// 反向：给定 `dO`，返回 `(dQ, dK, dV)`。`P` 必须还在（同一次 `forward` 之后）。
    pub fn backward(&self, grad_out: &[f32]) -> (Vec<f32>, Vec<f32>, Vec<f32>) {
        let need = self.min_len();
        assert!(grad_out.len() >= need, "dO 小于当前 stride 所需");
        self.queue
            .write_buffer(&self.do_, 0, bytemuck::cast_slice(&grad_out[..need]));

        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode_backward(&mut enc);
        self.queue.submit(Some(enc.finish()));

        let dq = self.read(&self.dq, need);
        let dk = self.read(&self.dk, need);
        let dv = self.read(&self.dv, need);
        (self.unstride(&dq), self.unstride(&dk), self.unstride(&dv))
    }

    pub(crate) fn encode_backward(&self, enc: &mut wgpu::CommandEncoder) {
        let n3 = self.bh * self.seq * self.d;
        // dP 与 dV 互不依赖，可以同 encoder 内连续派发。
        self.dispatch(enc, &self.k_dp, self.bh * self.seq * self.seq);
        self.dispatch(enc, &self.k_dv, n3);
        // dS 依赖 dP，必须先于 dQ/dK。
        self.dispatch(enc, &self.k_ds, self.bh * self.seq);
        self.dispatch(enc, &self.k_dq, n3);
        self.dispatch(enc, &self.k_dk, n3);
    }

    fn write_params(&self) {
        self.queue.write_buffer(
            &self.params,
            0,
            bytemuck::bytes_of(&Params {
                bh: self.bh as u32,
                seq: self.seq as u32,
                d: self.d as u32,
                causal: if self.causal { 1 } else { 0 },
                row_stride: self.row_stride as u32,
                bh_stride: self.bh_stride as u32,
                _pad0: 0,
                _pad1: 0,
                scale: self.scale,
                _pad2: 0.0,
                _pad3: 0.0,
                _pad4: 0.0,
            }),
        );
    }

    /// 打开因果遮罩：`j > i` 的位置权重恒为 0，梯度也自动为 0。
    pub fn set_causal(&mut self, causal: bool) {
        self.causal = causal;
        self.write_params();
    }

    /// 换 Q/K/V 的布局步长（元素为单位）。默认 `(d, seq*d)` 即紧凑连续。
    ///
    /// 用途一：多头把 Q 存成 `[head][batch][seq][dh]` 时步长不变，天然可用；
    /// 用途二：从一个大缓冲里只看某些列（`row_stride > d`）时不必先拷贝。
    pub fn set_strides(&mut self, row_stride: usize, bh_stride: usize) {
        assert!(row_stride >= self.d, "row_stride 不能小于头维度");
        assert!(
            bh_stride >= self.seq * row_stride,
            "bh_stride 不能重叠到下一块"
        );
        let need = (self.bh - 1) * bh_stride + (self.seq - 1) * row_stride + self.d;
        let cap = (self.q.size() / 4) as usize;
        assert!(
            need <= cap,
            "新 stride 需要 {need} 个元素，缓冲只分了 {cap} 个；stride 必须在构造时定"
        );
        self.row_stride = row_stride;
        self.bh_stride = bh_stride;
        self.write_params();
    }

    /// 温度（默认 `1/sqrt(d)`）。
    pub fn set_scale(&mut self, scale: f32) {
        self.scale = scale;
        self.write_params();
    }

    /// 按当前 stride，三个大缓冲至少要这么多元素。
    fn min_len(&self) -> usize {
        (self.bh - 1) * self.bh_stride + (self.seq - 1) * self.row_stride + self.d
    }

    /// 把带 stride 的布局压成紧凑 `[bh][seq][d]`，方便对拍。
    fn unstride(&self, data: &[f32]) -> Vec<f32> {
        let mut out = Vec::with_capacity(self.bh * self.seq * self.d);
        for b in 0..self.bh {
            for i in 0..self.seq {
                let base = b * self.bh_stride + i * self.row_stride;
                out.extend_from_slice(&data[base..base + self.d]);
            }
        }
        out
    }
}
