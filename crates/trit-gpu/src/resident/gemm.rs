//! 常驻前向专用 64×32 三值 GEMM 管线。
//!
//! 绑定组布局与 [`crate::matmul_wf32::Wf32Gpu`] 的 `Wf32Plan` 一致，
//! 只把 tile 从 16×16 扩大到 64×32。

use wgpu::ComputePipeline;

pub(super) fn pipeline(gpu: &crate::matmul_wf32::Wf32Gpu) -> ComputePipeline {
    let dev = &gpu.device;
    let layout = dev.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("wf32-tiled64x32"),
        bind_group_layouts: &[Some(&gpu.layout)],
        immediate_size: 0,
    });
    let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("wf32-tiled64x32"),
        source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32_tiled64x32.wgsl").into()),
    });
    dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: Some("wf32-tiled64x32"),
        layout: Some(&layout),
        module: &shader,
        entry_point: Some("main"),
        compilation_options: Default::default(),
        cache: None,
    })
}
