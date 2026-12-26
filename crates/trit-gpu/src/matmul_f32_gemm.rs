//! 训练侧 f32×f32 GEMM：`C[m][n] = Σ_k A[m][k]·B[k][n]`。
//!
//! 与推理侧的 `matmul_wf32` 不同：两侧都是 f32，没有任何三值位平面。
//! 两套内核：`Naive`（一线程一输出，参考实现）与 `Tiled`（16×16 共享内存分块）。
//! 选哪个由调用方按实测决定，见 `GemmKernel`。
//!
//! 三个层次的入口，训练循环按需选：
//! - [`F32GemmPlan::run`]：上传 + 一次 submit（dispatch 与回读同一个 encoder）+ 回读；
//! - [`F32GemmPlan::dispatch_only`]：只上传 + 派发 + submit，**不等**（连续多步可省同步）；
//! - [`F32GemmPlan::read_out`]：等 GPU 完 + 拷回 + 映射读。
//!
//! 拆这三个是为了能把「内核执行」和「同步 + 回读」分开计时——上一轮的教训是
//! 不测就优化容易打错靶子。

use bytemuck::{Pod, Zeroable};
use std::borrow::Cow;
use wgpu::util::DeviceExt;

use crate::matmul_wf32::Wf32Gpu;

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Params {
    m: u32,
    n: u32,
    k: u32,
    pad: u32,
}

/// 分块方式。`Naive` 只作参考实现对拍用。
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum GemmKernel {
    Naive,
    Tiled,
}

impl GemmKernel {
    fn entry(self) -> &'static str {
        match self {
            GemmKernel::Naive => "main",
            GemmKernel::Tiled => "main_tile64",
        }
    }
}

fn make_bgl(device: &wgpu::Device) -> wgpu::BindGroupLayout {
    let entries: Vec<wgpu::BindGroupLayoutEntry> = [
        wgpu::BufferBindingType::Storage { read_only: true },
        wgpu::BufferBindingType::Storage { read_only: true },
        wgpu::BufferBindingType::Storage { read_only: false },
        wgpu::BufferBindingType::Uniform,
    ]
    .iter()
    .enumerate()
    .map(|(i, ty)| wgpu::BindGroupLayoutEntry {
        binding: i as u32,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: *ty,
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    })
    .collect();
    device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("f32-gemm-bgl"),
        entries: &entries,
    })
}

fn make_pipeline(
    device: &wgpu::Device,
    bgl: &wgpu::BindGroupLayout,
    kernel: GemmKernel,
) -> wgpu::ComputePipeline {
    let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("f32-gemm"),
        source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("f32_gemm.wgsl"))),
    });
    let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("f32-gemm-layout"),
        bind_group_layouts: &[Some(bgl)],
        immediate_size: 0,
    });
    device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: Some(kernel.entry()),
        layout: Some(&layout),
        module: &module,
        entry_point: Some(kernel.entry()),
        compilation_options: Default::default(),
        cache: None,
    })
}

fn storage_ro() -> wgpu::BufferUsages {
    wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST
}

/// 缓冲常驻的 f32 GEMM：同形状反复调用请用它（训练循环的唯一正确选择）。
pub struct F32GemmPlan<'g> {
    gpu: &'g Wf32Gpu,
    m: usize,
    n: usize,
    k: usize,
    p_naive: wgpu::ComputePipeline,
    p_tiled: wgpu::ComputePipeline,
    a: wgpu::Buffer,
    b: wgpu::Buffer,
    out: wgpu::Buffer,
    staging: wgpu::Buffer,
    bind: wgpu::BindGroup,
    ext_a: bool,
    ext_b: bool,
}

impl<'g> F32GemmPlan<'g> {
    pub fn new(gpu: &'g Wf32Gpu, m: usize, n: usize, k: usize) -> Self {
        Self::with_inputs(gpu, m, n, k, None, None)
    }

    /// A/B 可以由外部缓冲提供（`Some`）：这样 dW 的输入能直接绑在上一层留下的
    /// 显存缓冲上（例如 `l1.b` 就是 `x` 的 `[batch][inp]` 行主序、`l2.b` 就是
    /// `hᵀ`），省掉一次 CPU 往返。外部输入不可 [`upload`](Self::upload)。
    pub fn with_inputs(
        gpu: &'g Wf32Gpu,
        m: usize,
        n: usize,
        k: usize,
        a_ext: Option<wgpu::Buffer>,
        b_ext: Option<wgpu::Buffer>,
    ) -> Self {
        let device = &gpu.device;
        let bgl = make_bgl(device);
        let p_naive = make_pipeline(device, &bgl, GemmKernel::Naive);
        let p_tiled = make_pipeline(device, &bgl, GemmKernel::Tiled);
        let ext_a = a_ext.is_some();
        let ext_b = b_ext.is_some();
        let a = a_ext.unwrap_or_else(|| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("gemm-a"),
                size: (m * k * 4) as u64,
                usage: storage_ro(),
                mapped_at_creation: false,
            })
        });
        let b = b_ext.unwrap_or_else(|| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("gemm-b"),
                size: (k * n * 4) as u64,
                usage: storage_ro(),
                mapped_at_creation: false,
            })
        });
        assert!(a.size() >= (m * k * 4) as u64, "外部 A 太小");
        assert!(b.size() >= (k * n * 4) as u64, "外部 B 太小");
        let out = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("gemm-out"),
            size: (m * n * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        let staging = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("gemm-staging"),
            size: (m * n * 4) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: None,
            contents: bytemuck::bytes_of(&Params {
                m: m as u32,
                n: n as u32,
                k: k as u32,
                pad: 0,
            }),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: a.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: b.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: out.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        Self {
            gpu,
            m,
            n,
            k,
            p_naive,
            p_tiled,
            a,
            b,
            out,
            staging,
            bind,
            ext_a,
            ext_b,
        }
    }

    /// A 缓冲：外部输入时它是上游内核直接写的目标。
    pub fn a_buffer(&self) -> &wgpu::Buffer {
        &self.a
    }

    /// B 缓冲：外部输入时它就是上游层的激活缓冲本身。
    pub fn b_buffer(&self) -> &wgpu::Buffer {
        &self.b
    }

    /// C 缓冲（`[m][n]` 行主序 f32）。
    pub fn out_buffer(&self) -> &wgpu::Buffer {
        &self.out
    }

    pub fn shape(&self) -> (usize, usize, usize) {
        (self.m, self.n, self.k)
    }

    /// 底层 GPU 句柄：调用方要把多个 plan 的回读并进一次 submit 时要用。
    pub fn gpu(&self) -> &'g Wf32Gpu {
        self.gpu
    }

    fn pipeline(&self, kernel: GemmKernel) -> &wgpu::ComputePipeline {
        match kernel {
            GemmKernel::Naive => &self.p_naive,
            GemmKernel::Tiled => &self.p_tiled,
        }
    }

    fn encode(&self, enc: &mut wgpu::CommandEncoder, kernel: GemmKernel) {
        let (gx, gy) = match kernel {
            GemmKernel::Naive => (((self.m * self.n) as u32).div_ceil(64), 1),
            GemmKernel::Tiled => ((self.n as u32).div_ceil(64), (self.m as u32).div_ceil(64)),
        };
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(self.pipeline(kernel));
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(gx, gy, 1);
    }

    /// 只上传 A/B，不派发。外部提供的输入不能上传（要在上游内核里写）。
    pub fn upload(&self, a: &[f32], b: &[f32]) {
        assert_eq!(a.len(), self.m * self.k, "a 长度");
        assert_eq!(b.len(), self.k * self.n, "b 长度");
        assert!(
            !self.ext_a && !self.ext_b,
            "该 plan 的 A/B 由外部缓冲提供，不能再 upload"
        );
        self.gpu
            .queue
            .write_buffer(&self.a, 0, bytemuck::cast_slice(a));
        self.gpu
            .queue
            .write_buffer(&self.b, 0, bytemuck::cast_slice(b));
    }

    /// 只把派发写进调用者的 encoder（不回读、不 submit）。
    pub fn encode_only(&self, enc: &mut wgpu::CommandEncoder, kernel: GemmKernel) {
        self.encode(enc, kernel);
    }

    /// 派发并 submit，**不等待、不回读**。缓冲内容须已由 [`upload`] 写好。
    pub fn dispatch_only(&self, kernel: GemmKernel) {
        let mut enc = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut enc, kernel);
        self.gpu.queue.submit([enc.finish()]);
    }

    /// 等 GPU 空闲。
    pub fn wait(&self) {
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll");
    }

    /// 把 C 抄进 staging，但**不 submit**——留给调用方合并进同一次提交。
    pub fn encode_copy_out(&self, enc: &mut wgpu::CommandEncoder) {
        let bytes = (self.m * self.n * 4) as u64;
        enc.copy_buffer_to_buffer(&self.out, 0, &self.staging, 0, bytes);
    }

    /// 映射 staging 并读回。**调用前该 staging 必须已经完成拷贝**。
    pub fn map_out(&self) -> Vec<f32> {
        let slice = self.staging.slice(..);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        self.wait();
        let data = slice.get_mapped_range().expect("map");
        let v: Vec<f32> = bytemuck::cast_slice(&data).to_vec();
        drop(data);
        self.staging.unmap();
        v
    }

    /// 把 C 拷回主机。会自带一次 submit + 等待。
    pub fn read_out(&self) -> Vec<f32> {
        let mut enc = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode_copy_out(&mut enc);
        self.gpu.queue.submit([enc.finish()]);
        self.map_out()
    }

    /// 完整一轮：上传 + 派发 + 回读，**只 submit 一次**（dispatch 与 copy 同 encoder）。
    pub fn run_kernel(&self, a: &[f32], b: &[f32], kernel: GemmKernel) -> Vec<f32> {
        self.upload(a, b);
        let mut enc = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut enc, kernel);
        self.encode_copy_out(&mut enc);
        self.gpu.queue.submit([enc.finish()]);
        self.map_out()
    }

    /// `a`：m×k 行主序；`b`：k×n 行主序；返回 m×n 行主序。走分块内核。
    pub fn run(&self, a: &[f32], b: &[f32]) -> Vec<f32> {
        self.run_kernel(a, b, GemmKernel::Tiled)
    }
}

/// 自带 device 的一次性入口（对拍、基准用；训练循环请用 [`F32GemmPlan`]）。
pub struct F32Gemm {
    device: wgpu::Device,
    queue: wgpu::Queue,
    bgl: wgpu::BindGroupLayout,
    p_naive: wgpu::ComputePipeline,
    p_tiled: wgpu::ComputePipeline,
}

impl F32Gemm {
    pub fn new() -> Option<Self> {
        pollster::block_on(Self::new_async())
    }

    async fn new_async() -> Option<Self> {
        let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
        let adapter = instance
            .request_adapter(&wgpu::RequestAdapterOptions::default())
            .await
            .ok()?;
        let limits = adapter.limits();
        let (device, queue) = adapter
            .request_device(&wgpu::DeviceDescriptor {
                required_limits: limits,
                ..Default::default()
            })
            .await
            .ok()?;
        let bgl = make_bgl(&device);
        let p_naive = make_pipeline(&device, &bgl, GemmKernel::Naive);
        let p_tiled = make_pipeline(&device, &bgl, GemmKernel::Tiled);
        Some(Self {
            device,
            queue,
            bgl,
            p_naive,
            p_tiled,
        })
    }

    /// `a`：m×k 行主序；`b`：k×n 行主序；返回 m×n 行主序。默认走分块内核。
    pub fn run(&self, m: usize, n: usize, k: usize, a: &[f32], b: &[f32]) -> Vec<f32> {
        self.run_kernel(m, n, k, a, b, GemmKernel::Tiled)
    }

    pub fn run_kernel(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a: &[f32],
        b: &[f32],
        kernel: GemmKernel,
    ) -> Vec<f32> {
        assert_eq!(a.len(), m * k, "a 长度");
        assert_eq!(b.len(), k * n, "b 长度");
        let bytes = (m * n * 4) as u64;
        let mk_in = |data: &[f32]| {
            self.device
                .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                    label: None,
                    contents: bytemuck::cast_slice(data),
                    usage: wgpu::BufferUsages::STORAGE,
                })
        };
        let a_b = mk_in(a);
        let b_b = mk_in(b);
        let out = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: bytes,
            usage: wgpu::BufferUsages::STORAGE
                | wgpu::BufferUsages::COPY_SRC
                | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params_b = self
            .device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::bytes_of(&Params {
                    m: m as u32,
                    n: n as u32,
                    k: k as u32,
                    pad: 0,
                }),
                usage: wgpu::BufferUsages::UNIFORM,
            });
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &self.bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: a_b.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: b_b.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: out.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: params_b.as_entire_binding(),
                },
            ],
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let (gx, gy) = match kernel {
                GemmKernel::Naive => (((m * n) as u32).div_ceil(64), 1),
                GemmKernel::Tiled => ((n as u32).div_ceil(16), (m as u32).div_ceil(16)),
            };
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
            pass.set_pipeline(match kernel {
                GemmKernel::Naive => &self.p_naive,
                GemmKernel::Tiled => &self.p_tiled,
            });
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(gx, gy, 1);
        }
        let staging = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: bytes,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        enc.copy_buffer_to_buffer(&out, 0, &staging, 0, bytes);
        self.queue.submit([enc.finish()]);

        let slice = staging.slice(..);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        self.device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll");
        let data = slice.get_mapped_range().expect("map");
        let v: Vec<f32> = bytemuck::cast_slice(&data).to_vec();
        drop(data);
        staging.unmap();
        v
    }
}
