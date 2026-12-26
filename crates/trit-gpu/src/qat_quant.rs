//! 设备端三值化：读 fp32 权重 + per-row scale，**直接写进 matmul 的位平面缓冲**。
//!
//! 为什么要有这个：CPU 侧 `pack_ternary` 曾占整步 47%，而且是 O(参数) 的单线程扫描。
//! 7B 时每步要过 1.8 GB 的 f32，CPU 这条路根本走不通（按实测 12 ns/元素约 84 s/步）。
//!
//! 零拷贝是关键：量化内核的输出缓冲就是 [`Wf32Plan::weight_buffers`] 返回的那两个，
//! 所以「量化 → 矩阵乘」之间不回主机。若把位平面读回 CPU 再上传，收益会全部赔进去。
//!
//! 两个入口：
//! - `main`：`[rows][cols]` 原序；
//! - `main_t`：转置，输出 `[cols][rows]`（给 dA 用，省掉 CPU 侧的转置拷贝）。

use bytemuck::{Pod, Zeroable};
use std::borrow::Cow;

use crate::matmul_wf32::Wf32Gpu;

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Params {
    rows: u32,
    cols: u32,
    words: u32,
    pad: u32,
}

/// 一次量化：`w` 是 `rows×cols` 的 fp32，`s` 是 `rows` 个 scale。
pub struct QuantPlan<'g> {
    gpu: &'g Wf32Gpu,
    rows: usize,
    cols: usize,
    words: usize,
    transposed: bool,
    w: wgpu::Buffer,
    s: wgpu::Buffer,
    pos: wgpu::Buffer,
    neg: wgpu::Buffer,
    _params: wgpu::Buffer,
    bind: wgpu::BindGroup,
    pipeline: wgpu::ComputePipeline,
    owned: bool,
}

impl<'g> QuantPlan<'g> {
    /// 输出写进外部缓冲（`Wf32Plan` 的权重位平面），零拷贝。
    pub fn into_buffers(
        gpu: &'g Wf32Gpu,
        rows: usize,
        cols: usize,
        transposed: bool,
        pos: wgpu::Buffer,
        neg: wgpu::Buffer,
    ) -> Self {
        let words = if transposed {
            rows.div_ceil(32)
        } else {
            cols.div_ceil(32)
        };
        let rows_out = if transposed { cols } else { rows };
        assert_eq!(
            pos.size(),
            (rows_out * words * 4) as u64,
            "pos 缓冲尺寸不符"
        );
        assert_eq!(
            neg.size(),
            (rows_out * words * 4) as u64,
            "neg 缓冲尺寸不符"
        );
        Self::build(gpu, rows, cols, transposed, pos, neg, false)
    }

    /// 自持输出缓冲（测试、独立使用）。
    pub fn new(gpu: &'g Wf32Gpu, rows: usize, cols: usize, transposed: bool) -> Self {
        let words = if transposed {
            rows.div_ceil(32)
        } else {
            cols.div_ceil(32)
        };
        let rows_out = if transposed { cols } else { rows };
        let mk = || {
            gpu.device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("quant-plane"),
                size: (rows_out * words * 4) as u64,
                usage: wgpu::BufferUsages::STORAGE
                    | wgpu::BufferUsages::COPY_SRC
                    | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            })
        };
        let (pos, neg) = (mk(), mk());
        Self::build(gpu, rows, cols, transposed, pos, neg, true)
    }

    fn build(
        gpu: &'g Wf32Gpu,
        rows: usize,
        cols: usize,
        transposed: bool,
        pos: wgpu::Buffer,
        neg: wgpu::Buffer,
        owned: bool,
    ) -> Self {
        let words = if transposed {
            rows.div_ceil(32)
        } else {
            cols.div_ceil(32)
        };
        let device = &gpu.device;
        let w = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quant-w"),
            size: (rows * cols * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let s = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quant-s"),
            size: (rows * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quant-params"),
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let p = Params {
            rows: rows as u32,
            cols: cols as u32,
            words: words as u32,
            pad: 0,
        };
        gpu.queue.write_buffer(&params, 0, bytemuck::bytes_of(&p));

        let bgl_entries: Vec<wgpu::BindGroupLayoutEntry> = (0..5)
            .map(|b| wgpu::BindGroupLayoutEntry {
                binding: b,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: if b == 4 {
                        wgpu::BufferBindingType::Uniform
                    } else if b < 2 {
                        wgpu::BufferBindingType::Storage { read_only: true }
                    } else {
                        wgpu::BufferBindingType::Storage { read_only: false }
                    },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            })
            .collect();
        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("quant-bgl"),
            entries: &bgl_entries,
        });
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("quant"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("quant.wgsl"))),
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("quant-layout"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("quant"),
            layout: Some(&layout),
            module: &module,
            entry_point: Some(if transposed { "main_t" } else { "main" }),
            compilation_options: Default::default(),
            cache: None,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("quant-bind"),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: w.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: s.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: pos.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: neg.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        Self {
            gpu,
            rows,
            cols,
            words,
            transposed,
            w,
            s,
            pos,
            neg,
            _params: params,
            bind,
            pipeline,
            owned,
        }
    }

    /// 上传 `w`（`rows×cols`）与 `s`（`rows`），派发一次量化。不等待完成。
    ///
    /// 由于后续 matmul 在同一个 queue 上，顺序提交天然保证看到结果；
    /// 只有需要读回结果时才要显式同步。
    pub fn dispatch(&self, w: &[f32], s: &[f32]) {
        assert_eq!(w.len(), self.rows * self.cols, "w 长度");
        assert_eq!(s.len(), self.rows, "s 长度");
        self.gpu
            .queue
            .write_buffer(&self.w, 0, bytemuck::cast_slice(w));
        self.gpu
            .queue
            .write_buffer(&self.s, 0, bytemuck::cast_slice(s));

        let out_rows = if self.transposed {
            self.cols
        } else {
            self.rows
        };
        let threads = (out_rows * self.words) as u32;
        let mut enc = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &self.bind, &[]);
            pass.dispatch_workgroups(threads.div_ceil(64), 1, 1);
        }
        self.gpu.queue.submit([enc.finish()]);
    }

    /// 读回位平面（**仅用于对拍**；生产路径不许走这里，否则零拷贝的意义就没了）。
    pub fn read_planes(&self) -> (Vec<u32>, Vec<u32>) {
        assert!(
            self.owned,
            "into_buffers 的输出缓冲不归本计划所有，请用自持版本读回"
        );
        let gpu = self.gpu;
        let out_rows = if self.transposed {
            self.cols
        } else {
            self.rows
        };
        let bytes = (out_rows * self.words * 4) as u64;
        let staging = gpu.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: bytes,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let mut enc = gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(&self.pos, 0, &staging, 0, bytes);
        gpu.queue.submit([enc.finish()]);
        let pos = read_u32(&gpu.device, &staging, bytes);

        let staging2 = gpu.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: bytes,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let mut enc = gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(&self.neg, 0, &staging2, 0, bytes);
        gpu.queue.submit([enc.finish()]);
        let neg = read_u32(&gpu.device, &staging2, bytes);
        (pos, neg)
    }

    /// 等所有已提交的工作完成（测试里保证 read_planes 看得到 dispatch 的结果）。
    pub fn wait(&self) {
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll");
    }

    /// 输出的那两个缓冲（零拷贝路径要交给 matmul 用）。
    pub fn output_buffers(&self) -> (&wgpu::Buffer, &wgpu::Buffer) {
        (&self.pos, &self.neg)
    }
}

fn read_u32(device: &wgpu::Device, buf: &wgpu::Buffer, bytes: u64) -> Vec<u32> {
    let slice = buf.slice(..bytes);
    slice.map_async(wgpu::MapMode::Read, |_| {});
    device
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("poll");
    let data = slice.get_mapped_range().expect("map");
    let v: Vec<u32> = bytemuck::cast_slice(&data).to_vec();
    drop(data);
    buf.unmap();
    v
}
// ---------- 一次派发同时产出原序与转置位平面 ----------

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct DualParams {
    rows: u32,
    cols: u32,
    wn: u32,
    wt: u32,
}

/// 共享一次权重上传、一次派发，同时写出原序与转置两组位平面。
///
/// 用途：前向要 `W`、dA 要 `Wᵀ`，原先两个 `QuantPlan` 各读一遍权重。
/// 在 40 K 参数上只是白传 32 KB，在 7B 上就是同一个 1.75 GB 位平面搬两趟。
pub struct QuantDual<'g> {
    gpu: &'g Wf32Gpu,
    rows: usize,
    cols: usize,
    w: wgpu::Buffer,
    s: wgpu::Buffer,
    _params: wgpu::Buffer,
    bind: wgpu::BindGroup,
    pipeline: wgpu::ComputePipeline,
}

impl<'g> QuantDual<'g> {
    /// 四个位平面都是外部缓冲（`Wf32Plan` 的权重位平面），零拷贝。
    pub fn into_buffers(
        gpu: &'g Wf32Gpu,
        rows: usize,
        cols: usize,
        pos: wgpu::Buffer,
        neg: wgpu::Buffer,
        pos_t: wgpu::Buffer,
        neg_t: wgpu::Buffer,
    ) -> Self {
        let wn = cols.div_ceil(32);
        let wt = rows.div_ceil(32);
        assert_eq!(pos.size(), (rows * wn * 4) as u64, "pos 尺寸");
        assert_eq!(neg.size(), (rows * wn * 4) as u64, "neg 尺寸");
        assert_eq!(pos_t.size(), (cols * wt * 4) as u64, "pos_t 尺寸");
        assert_eq!(neg_t.size(), (cols * wt * 4) as u64, "neg_t 尺寸");

        let device = &gpu.device;
        let w = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quantdual-w"),
            size: (rows * cols * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let s = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quantdual-s"),
            size: (rows * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quantdual-params"),
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        gpu.queue.write_buffer(
            &params,
            0,
            bytemuck::bytes_of(&DualParams {
                rows: rows as u32,
                cols: cols as u32,
                wn: wn as u32,
                wt: wt as u32,
            }),
        );

        let bgl_entries: Vec<wgpu::BindGroupLayoutEntry> = (0..7)
            .map(|b| wgpu::BindGroupLayoutEntry {
                binding: b,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: if b == 6 {
                        wgpu::BufferBindingType::Uniform
                    } else if b < 2 {
                        wgpu::BufferBindingType::Storage { read_only: true }
                    } else {
                        wgpu::BufferBindingType::Storage { read_only: false }
                    },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            })
            .collect();
        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("quantdual-bgl"),
            entries: &bgl_entries,
        });
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("quantdual"),
            source: wgpu::ShaderSource::Wgsl(std::borrow::Cow::Borrowed(include_str!(
                "quant.wgsl"
            ))),
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("quantdual-layout"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("quantdual"),
            layout: Some(&layout),
            module: &module,
            entry_point: Some("main_dual"),
            compilation_options: Default::default(),
            cache: None,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("quantdual-bind"),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: w.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: s.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: pos.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: neg.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: pos_t.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: neg_t.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 6,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        Self {
            gpu,
            rows,
            cols,
            w,
            s,
            _params: params,
            bind,
            pipeline,
        }
    }

    /// 上传一次权重与 scale，派发一次，两组位平面同时写好。不等待完成。
    pub fn dispatch(&self, w: &[f32], s: &[f32]) {
        assert_eq!(w.len(), self.rows * self.cols, "w 长度");
        assert_eq!(s.len(), self.rows, "s 长度");
        self.gpu
            .queue
            .write_buffer(&self.w, 0, bytemuck::cast_slice(w));
        self.gpu
            .queue
            .write_buffer(&self.s, 0, bytemuck::cast_slice(s));
        let wn = self.cols.div_ceil(32);
        let wt = self.rows.div_ceil(32);
        let total = (self.rows * wn + self.cols * wt) as u32;
        let mut enc = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &self.bind, &[]);
            pass.dispatch_workgroups(total.div_ceil(64), 1, 1);
        }
        self.gpu.queue.submit([enc.finish()]);
    }
}

// ---------------------------------------------------------------------------
// 设备端量化绑定：`w` / `s` 直接读显存里的缓冲，主机不参与。
// ---------------------------------------------------------------------------

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct BindParams {
    rows: u32,
    cols: u32,
    wn: u32,
    wt: u32,
}

/// 与 [`QuantDual`] 同一个内核，但把 `w` / `s` 交给外部缓冲。
///
/// 用它的原因：`lat` 现在住在显存里（`AdamDev` 的 `w`），每步再拷一份到主机、
/// 量化、传回位平面纯属浪费。四个位平面仍是外部缓冲（`Wf32Plan` 自己的），
/// 所以 `lat → 位平面` 这一步全程不出显存。
pub struct QuantBind<'g> {
    gpu: &'g Wf32Gpu,
    rows: usize,
    cols: usize,
    pipeline: wgpu::ComputePipeline,
    bgl: wgpu::BindGroupLayout,
    pos: wgpu::Buffer,
    neg: wgpu::Buffer,
    pos_t: wgpu::Buffer,
    neg_t: wgpu::Buffer,
    prm: wgpu::Buffer,
}

impl<'g> QuantBind<'g> {
    pub fn new(
        gpu: &'g Wf32Gpu,
        rows: usize,
        cols: usize,
        pos: wgpu::Buffer,
        neg: wgpu::Buffer,
        pos_t: wgpu::Buffer,
        neg_t: wgpu::Buffer,
    ) -> Self {
        let wn = cols.div_ceil(32);
        let wt = rows.div_ceil(32);
        assert_eq!(pos.size(), (rows * wn * 4) as u64, "pos 尺寸");
        assert_eq!(neg.size(), (rows * wn * 4) as u64, "neg 尺寸");
        assert_eq!(pos_t.size(), (cols * wt * 4) as u64, "pos_t 尺寸");
        assert_eq!(neg_t.size(), (cols * wt * 4) as u64, "neg_t 尺寸");

        let device = &gpu.device;
        let bgl_entries: Vec<wgpu::BindGroupLayoutEntry> = (0..7)
            .map(|b| wgpu::BindGroupLayoutEntry {
                binding: b,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: if b == 6 {
                        wgpu::BufferBindingType::Uniform
                    } else if b < 2 {
                        wgpu::BufferBindingType::Storage { read_only: true }
                    } else {
                        wgpu::BufferBindingType::Storage { read_only: false }
                    },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            })
            .collect();
        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("quantbind-bgl"),
            entries: &bgl_entries,
        });
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("quantbind"),
            source: wgpu::ShaderSource::Wgsl(std::borrow::Cow::Borrowed(include_str!(
                "quant.wgsl"
            ))),
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("quantbind-layout"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("quantbind"),
            layout: Some(&layout),
            module: &module,
            entry_point: Some("main_dual"),
            compilation_options: Default::default(),
            cache: None,
        });
        let prm = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("quantbind-params"),
            size: 16,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        gpu.queue.write_buffer(
            &prm,
            0,
            bytemuck::bytes_of(&BindParams {
                rows: rows as u32,
                cols: cols as u32,
                wn: wn as u32,
                wt: wt as u32,
            }),
        );

        Self {
            gpu,
            rows,
            cols,
            pipeline,
            bgl,
            pos,
            neg,
            pos_t,
            neg_t,
            prm,
        }
    }

    pub fn shape(&self) -> (usize, usize) {
        (self.rows, self.cols)
    }

    /// 把量化派发写进调用者的 encoder；`w` / `s` 必须是显存缓冲。不 submit。
    pub fn encode(&self, enc: &mut wgpu::CommandEncoder, w: &wgpu::Buffer, s: &wgpu::Buffer) {
        let bind = self
            .gpu
            .device
            .create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("quantbind"),
                layout: &self.bgl,
                entries: &[
                    wgpu::BindGroupEntry {
                        binding: 0,
                        resource: w.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 1,
                        resource: s.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 2,
                        resource: self.pos.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 3,
                        resource: self.neg.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 4,
                        resource: self.pos_t.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 5,
                        resource: self.neg_t.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 6,
                        resource: self.prm.as_entire_binding(),
                    },
                ],
            });
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &bind, &[]);
        // main_dual: one invocation per packed word, including both tails.
        let threads = self.rows * self.cols.div_ceil(32) + self.cols * self.rows.div_ceil(32);
        pass.dispatch_workgroups(threads.div_ceil(64) as u32, 1, 1);
    }
}
