//! LayerNorm 前向 + 投影激活打包融合（`ln_proj.wgsl::ln_pack_fwd`）。
//!
//! 一次派发同时产出 LayerNorm 输出 `y[rows][d]` 与紧随其后的 WF32 投影激活
//! `b_col[rows][kpad]`（列主序、每列补齐到 `kpad = ceil(d/32)*32`、尾部补零），
//! 省掉「写 y → 再拷贝并补零进投影激活」的第二次搬运。数学与 [`crate::ln::LayerNorm::forward`]
//! 一致（同一两遍法 mean/var、同一 eps=1e-5）。

use std::borrow::Cow;

use crate::matmul_wf32::Wf32Gpu;

const EPS: f32 = 1e-5;

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Params {
    rows: u32,
    d: u32,
    kpad: u32,
    pad0: u32,
    eps: f32,
    pad1: f32,
    pad2: f32,
    pad3: f32,
}

fn storage(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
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

/// 融合的 LayerNorm + 投影输入打包计划。
pub struct LnProjPack<'g> {
    gpu: &'g Wf32Gpu,
    rows: usize,
    d: usize,
    kpad: usize,
    pipeline: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    x: wgpu::Buffer,
    gain: wgpu::Buffer,
    bias: wgpu::Buffer,
    _xh: wgpu::Buffer,
    _rstd: wgpu::Buffer,
    y: wgpu::Buffer,
    bcol: wgpu::Buffer,
    staging: wgpu::Buffer,
}

impl<'g> LnProjPack<'g> {
    pub fn new(gpu: &'g Wf32Gpu, rows: usize, d: usize) -> Self {
        assert!(rows > 0 && d > 0, "LnProjPack 维度必须 > 0");
        let device = &gpu.device;
        let queue = &gpu.queue;
        let kpad = d.div_ceil(32) * 32;
        let us = wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_SRC
            | wgpu::BufferUsages::COPY_DST;
        let mk = |label: &str, len: usize| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: ((len * 4).max(4)) as u64,
                usage: us,
                mapped_at_creation: false,
            })
        };
        let x = mk("lnp-x", rows * d);
        let gain = mk("lnp-gain", d);
        let bias = mk("lnp-bias", d);
        let xh = mk("lnp-xh", rows * d);
        let rstd = mk("lnp-rstd", rows);
        let y = mk("lnp-y", rows * d);
        let bcol = mk("lnp-bcol", rows * kpad);
        let staging = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("lnp-stage"),
            size: ((rows * (d + kpad) * 4).max(4)) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("lnp-p"),
            size: 32,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        queue.write_buffer(
            &params,
            0,
            bytemuck::bytes_of(&Params {
                rows: rows as u32,
                d: d as u32,
                kpad: kpad as u32,
                pad0: 0,
                eps: EPS,
                pad1: 0.0,
                pad2: 0.0,
                pad3: 0.0,
            }),
        );
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("ln-proj"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("ln_proj.wgsl"))),
        });
        let entries = [
            wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
            storage(1, true),
            storage(2, true),
            storage(3, true),
            storage(4, false),
            storage(5, false),
            storage(6, false),
            storage(7, false),
        ];
        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("ln-proj"),
            entries: &entries,
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("ln-proj"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("ln_pack_fwd"),
            layout: Some(&layout),
            module: &module,
            entry_point: Some("ln_pack_fwd"),
            compilation_options: Default::default(),
            cache: None,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("ln-proj"),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: params.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: x.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: gain.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: bias.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: xh.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: rstd.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 6,
                    resource: y.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 7,
                    resource: bcol.as_entire_binding(),
                },
            ],
        });
        Self {
            gpu,
            rows,
            d,
            kpad,
            pipeline,
            bind,
            x,
            gain,
            bias,
            _xh: xh,
            _rstd: rstd,
            y,
            bcol,
            staging,
        }
    }

    pub fn kpad(&self) -> usize {
        self.kpad
    }

    /// 上传 `x[rows][d]`、`gain[d]`、`bias[d]`。
    pub fn upload(&self, x: &[f32], gain: &[f32], bias: &[f32]) {
        assert_eq!(x.len(), self.rows * self.d, "x 长度");
        assert_eq!(gain.len(), self.d, "gain 长度");
        assert_eq!(bias.len(), self.d, "bias 长度");
        let q = &self.gpu.queue;
        q.write_buffer(&self.x, 0, bytemuck::cast_slice(x));
        q.write_buffer(&self.gain, 0, bytemuck::cast_slice(gain));
        q.write_buffer(&self.bias, 0, bytemuck::cast_slice(bias));
    }

    /// 把融合派发写进 encoder（一行一个 workgroup）。
    pub fn encode(&self, encoder: &mut wgpu::CommandEncoder) {
        let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.rows as u32, 1, 1);
    }

    /// 执行并读回 `(y[rows][d], b_col[rows][kpad])`。
    pub fn run(&self) -> (Vec<f32>, Vec<f32>) {
        let mut encoder = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut encoder);
        let y_bytes = (self.rows * self.d * 4) as u64;
        let b_bytes = (self.rows * self.kpad * 4) as u64;
        encoder.copy_buffer_to_buffer(&self.y, 0, &self.staging, 0, y_bytes);
        encoder.copy_buffer_to_buffer(&self.bcol, 0, &self.staging, y_bytes, b_bytes);
        self.gpu.queue.submit([encoder.finish()]);
        self.staging
            .slice(..)
            .map_async(wgpu::MapMode::Read, |_| {});
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll ln_proj");
        let data = {
            let view = self
                .staging
                .slice(..)
                .get_mapped_range()
                .expect("map ln_proj");
            view.to_vec()
        };
        self.staging.unmap();
        let all: Vec<f32> = data
            .as_chunks::<4>()
            .0
            .iter()
            .map(|c| f32::from_le_bytes(*c))
            .collect();
        (
            all[..self.rows * self.d].to_vec(),
            all[self.rows * self.d..].to_vec(),
        )
    }
}
