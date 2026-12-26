//! 三值权重 × f32 激活的 GPU 矩阵乘（WGSL）。
//!
//! 与 [`crate::matmul`] 的「三值 × 三值」不同：B 是 f32 激活，A 仍是双导轨三值权重。
//! 用途是一步生成器的 conv：im2col 后的补丁是 f32，权重是三值。

use crate::bench::{storage, storage_with, uniform};
use crate::matmul_wf32_plan::{Wf32Kernel, Wf32Plan};

pub const WORKGROUP: u32 = 64;

/// 复用 device / pipeline 的 WF32 执行器；每次 `run` 只建数据缓冲。
///
/// 同形状反复推理请改用 [`Wf32Plan`]：缓冲常驻显存，还能多层的合进一个 submit。
pub struct Wf32Gpu {
    pub(crate) device: wgpu::Device,
    pub(crate) queue: wgpu::Queue,
    pub(crate) tuning: crate::matmul_wf32_plan::Tuning,
    pub(crate) pipeline_sparse: wgpu::ComputePipeline,
    pub(crate) pipeline: wgpu::ComputePipeline,
    pub(crate) pipeline_reg4: wgpu::ComputePipeline,
    pub(crate) pipeline_tiled: wgpu::ComputePipeline,
    pub(crate) pipeline_transpose: wgpu::ComputePipeline,
    pub(crate) layout: wgpu::BindGroupLayout,
    pub(crate) layout_transpose: wgpu::BindGroupLayout,
}

impl Wf32Gpu {
    pub fn new() -> Option<Self> {
        pollster::block_on(Self::new_async())
    }

    /// 借用底层 device / queue（给同卡上的其它 plan 用，避免另开逻辑设备）。
    pub fn device(&self) -> &wgpu::Device {
        &self.device
    }

    pub fn queue(&self) -> &wgpu::Queue {
        &self.queue
    }

    async fn new_async() -> Option<Self> {
        let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
        let adapter = instance
            .request_adapter(&wgpu::RequestAdapterOptions::default())
            .await
            .ok()?;
        // 用 adapter 的真实上限，不要 `DeviceDescriptor::default()`：后者是 wgpu 的
        // 保守默认（单缓冲 256 MB、storage 绑定 128 MB），H=4096 时 w1 的 dW 就是
        // 11008×4096×4 = 180 MB，建缓冲直接 panic（P9-75）。
        let (device, queue) = adapter
            .request_device(&wgpu::DeviceDescriptor {
                required_limits: adapter.limits(),
                ..Default::default()
            })
            .await
            .ok()?;
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("matmul-wf32"),
            source: wgpu::ShaderSource::Wgsl(include_str!("matmul_wf32.wgsl").into()),
        });
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: None,
            entries: &[
                storage(0),
                storage(1),
                storage(2),
                storage_with(3, false),
                uniform(4),
            ],
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None,
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("matmul-wf32"),
            layout: Some(&pipeline_layout),
            module: &shader,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        let sparse = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("wf32-sparse"),
            source: wgpu::ShaderSource::Wgsl(include_str!("matmul_wf32_sparse.wgsl").into()),
        });
        let pipeline_sparse = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("wf32-sparse"),
            layout: Some(&pipeline_layout),
            module: &sparse,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        let shader_reg4 = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("matmul-wf32-reg4"),
            source: wgpu::ShaderSource::Wgsl(include_str!("matmul_wf32_reg4.wgsl").into()),
        });
        let pipeline_reg4 = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("matmul-wf32-reg4"),
            layout: Some(&pipeline_layout),
            module: &shader_reg4,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        let shader_tiled = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("matmul-wf32-tiled"),
            source: wgpu::ShaderSource::Wgsl(include_str!("matmul_wf32_tiled.wgsl").into()),
        });
        let pipeline_tiled = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("matmul-wf32-tiled"),
            layout: Some(&pipeline_layout),
            module: &shader_tiled,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout_transpose = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("wf32-transpose"),
            entries: &[storage(0), storage_with(1, false), uniform(2)],
        });
        let transpose_pipeline_layout =
            device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: None,
                bind_group_layouts: &[Some(&layout_transpose)],
                immediate_size: 0,
            });
        let shader_transpose = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("matmul-wf32-transpose"),
            source: wgpu::ShaderSource::Wgsl(include_str!("matmul_wf32_transpose.wgsl").into()),
        });
        let pipeline_transpose = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("matmul-wf32-transpose"),
            layout: Some(&transpose_pipeline_layout),
            module: &shader_transpose,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
        Some(Self {
            device,
            queue,
            tuning: Default::default(),
            pipeline_sparse,
            pipeline,
            pipeline_reg4,
            pipeline_tiled,
            pipeline_transpose,
            layout,
            layout_transpose,
        })
    }

    /// `C[m][n] = Σ_k A[m][k]·B[n][k]`。
    ///
    /// - `a_pos/a_neg`：`m` 行 × `words` 字（`words = ceil(k/32)`）；
    /// - `b`：`n` 列 × `words*32` 个 f32（每列补齐，列主序）；
    /// - 返回 `m × n` 行主序 f32。
    ///
    /// 下面的 `run*` 每次新建缓冲，适合一次性调用；同形状反复推理请建 [`Wf32Plan`]。
    pub fn plan(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a_pos: &[u32],
        a_neg: &[u32],
        b: &[f32],
    ) -> Wf32Plan<'_> {
        Wf32Plan::new(self, m, n, k, a_pos, a_neg, b)
    }

    /// 原始内核：一线程一输出（保留为 A/B 基线）。
    pub fn run(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a_pos: &[u32],
        a_neg: &[u32],
        b: &[f32],
    ) -> Vec<f32> {
        self.plan(m, n, k, a_pos, a_neg, b)
            .run(Some(Wf32Kernel::Scalar))
    }

    /// 四列阻塞：每个 k word 的 A 位只取一次，B 用 vec4 装载。
    pub fn run_reg4(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a_pos: &[u32],
        a_neg: &[u32],
        b: &[f32],
    ) -> Vec<f32> {
        self.plan(m, n, k, a_pos, a_neg, b)
            .run(Some(Wf32Kernel::Reg4))
    }

    /// 16×16 共享内存 tile：B 在 workgroup 内被 16 行复用。
    pub fn run_tiled(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a_pos: &[u32],
        a_neg: &[u32],
        b: &[f32],
    ) -> Vec<f32> {
        self.plan(m, n, k, a_pos, a_neg, b)
            .run(Some(Wf32Kernel::Tiled))
    }

    /// 自动选核：第一次按形状规则，调用 `Wf32Plan::autotune` 后复用实测结果。
    pub fn run_auto(
        &self,
        m: usize,
        n: usize,
        k: usize,
        a_pos: &[u32],
        a_neg: &[u32],
        b: &[f32],
    ) -> Vec<f32> {
        self.plan(m, n, k, a_pos, a_neg, b).run(None)
    }
}

/// 便捷入口：每次新建执行器（基准请复用 [`Wf32Gpu`]）。
pub fn matmul_wf32(
    m: usize,
    n: usize,
    k: usize,
    a_pos: &[u32],
    a_neg: &[u32],
    b: &[f32],
) -> Option<Vec<f32>> {
    Some(Wf32Gpu::new()?.run_auto(m, n, k, a_pos, a_neg, b))
}

#[cfg(test)]
mod tests;
