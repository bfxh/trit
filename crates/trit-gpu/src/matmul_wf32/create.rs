use super::Wf32Gpu;
use crate::bench::{storage, storage_with, uniform};

impl Wf32Gpu {
    pub fn new() -> Option<Self> {
        pollster::block_on(Self::new_async())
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
            source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32.wgsl").into()),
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
            source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32_sparse.wgsl").into()),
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
            source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32_reg4.wgsl").into()),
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
            source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32_tiled.wgsl").into()),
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
            source: wgpu::ShaderSource::Wgsl(include_str!("../matmul_wf32_transpose.wgsl").into()),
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
            instance,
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
}
