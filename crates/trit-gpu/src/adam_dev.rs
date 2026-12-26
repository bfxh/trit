//! 常驻显存的 Adam：`w` 也在设备上，每步原地更新，**不回读**。
//!
//! 和 [`crate::adam::Adam`] 的区别只有一处，但正是最后一块搬运：
//! 那个版本 `w` 以主机为权威（FD 校验需要），每步上传 `w` + 上传 `g` + 回读新 `w`；
//! 这里 `w`/`m`/`v` 都在显存里打转，主机只上传梯度，不拿回任何东西。
//!
//! D=512 时一步的 `lat` 往返是 30 MB，这一项原先要 15 ms。

use bytemuck::{Pod, Zeroable};

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
pub(crate) struct P {
    n: u32,
    lr: f32,
    lr_eff: f32,
    b1: f32,
    b2: f32,
    eps: f32,
    wd: f32,
    _pad: f32,
}

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct RS {
    n: u32,
    k: u32,
    _a: u32,
    _b: u32,
}

pub struct AdamDev {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pipeline: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    prm: wgpu::Buffer,
    rs_pipeline: wgpu::ComputePipeline,
    rs_bgl: wgpu::BindGroupLayout,
    rs_prm: wgpu::Buffer,
    w: wgpu::Buffer,
    g: wgpu::Buffer,
    m: wgpu::Buffer,
    v: wgpu::Buffer,
    stage: wgpu::Buffer,
    n: u32,
    t: u32,
    pub lr: f32,
    pub b1: f32,
    pub b2: f32,
    pub eps: f32,
    pub wd: f32,
}

fn mk(device: &wgpu::Device, n: usize, label: &str) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor {
        label: Some(label),
        size: (n * 4).max(16) as u64,
        usage: wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_DST
            | wgpu::BufferUsages::COPY_SRC,
        mapped_at_creation: false,
    })
}

impl AdamDev {
    pub fn new(
        gpu: &crate::matmul_wf32::Wf32Gpu,
        n: usize,
        lr: f32,
        b1: f32,
        b2: f32,
        eps: f32,
        wd: f32,
    ) -> Self {
        let device = gpu.device().clone();
        let queue = gpu.queue().clone();
        let sm = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("adam-dev"),
            source: wgpu::ShaderSource::Wgsl(include_str!("adam.wgsl").into()),
        });
        let entries: Vec<wgpu::BindGroupLayoutEntry> = (0..5)
            .map(|b| wgpu::BindGroupLayoutEntry {
                binding: b,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: if b == 0 {
                        wgpu::BufferBindingType::Uniform
                    } else if b == 2 {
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
            label: Some("adam-dev"),
            entries: &entries,
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("adam-dev"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("adam-dev"),
            layout: Some(&layout),
            module: &sm,
            entry_point: Some("adam_step"),
            compilation_options: Default::default(),
            cache: None,
        });
        // 行缩放：把 dW（显存里）× s 折成 Adam 的梯度，主机不碰。
        let rs_sm = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("row-scale"),
            source: wgpu::ShaderSource::Wgsl(include_str!("row_scale.wgsl").into()),
        });
        let rs_entries = [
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
            wgpu::BindGroupLayoutEntry {
                binding: 1,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Storage { read_only: true },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
            wgpu::BindGroupLayoutEntry {
                binding: 2,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Storage { read_only: true },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
            wgpu::BindGroupLayoutEntry {
                binding: 3,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Storage { read_only: false },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
        ];
        let rs_bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("row-scale"),
            entries: &rs_entries,
        });
        let rs_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("row-scale"),
            bind_group_layouts: &[Some(&rs_bgl)],
            immediate_size: 0,
        });
        let rs_pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("row-scale"),
            layout: Some(&rs_layout),
            module: &rs_sm,
            entry_point: Some("row_scale"),
            compilation_options: Default::default(),
            cache: None,
        });
        let rs_prm = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("row-scale-prm"),
            size: std::mem::size_of::<RS>() as u64,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let prm = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-dev-prm"),
            size: std::mem::size_of::<P>() as u64,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let (w, g, m, v) = (
            mk(&device, n, "adam-dev-w"),
            mk(&device, n, "adam-dev-g"),
            mk(&device, n, "adam-dev-m"),
            mk(&device, n, "adam-dev-v"),
        );
        let zeros = vec![0u8; n * 4];
        queue.write_buffer(&m, 0, &zeros);
        queue.write_buffer(&v, 0, &zeros);
        let stage = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-dev-stage"),
            size: (n * 4).max(16) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("adam-dev"),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: prm.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: w.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: g.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: m.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: v.as_entire_binding(),
                },
            ],
        });
        Self {
            device,
            queue,
            pipeline,
            bind,
            prm,
            rs_pipeline,
            rs_bgl,
            rs_prm,
            w,
            g,
            m,
            v,
            stage,
            n: n as u32,
            t: 0,
            lr,
            b1,
            b2,
            eps,
            wd,
        }
    }

    pub fn len(&self) -> usize {
        self.n as usize
    }

    pub fn is_empty(&self) -> bool {
        self.n == 0
    }

    /// 初始化权重（只在构造时调一次）。
    pub fn load(&self, w: &[f32]) {
        assert_eq!(w.len(), self.n as usize, "w 长度");
        self.queue.write_buffer(&self.w, 0, bytemuck::cast_slice(w));
    }

    /// 给量化器用的权重句柄——`lat` 就在这块缓冲里，不用拷出来。
    pub fn w_buffer(&self) -> &wgpu::Buffer {
        &self.w
    }

    /// 原地走一步：上传梯度、写参数、派发。**不回读**，也不 submit。
    pub fn encode_step(&mut self, enc: &mut wgpu::CommandEncoder, g: &[f32]) {
        assert_eq!(g.len(), self.n as usize, "g 长度");
        self.advance();
        self.queue.write_buffer(&self.g, 0, bytemuck::cast_slice(g));
        self.encode_adam(enc);
    }

    /// 梯度已在 `g` 缓冲里（例如被 [`encode_step_scaled`] 写过），直接派发 Adam。
    fn encode_adam(&mut self, enc: &mut wgpu::CommandEncoder) {
        let groups = self.n.div_ceil(256);
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
            label: Some("adam-dev"),
            timestamp_writes: None,
        });
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(groups, 1, 1);
    }

    /// 回读当前权重（评估、对拍用；训练循环不需要）。
    pub fn read_w(&self) -> Vec<f32> {
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(&self.w, 0, &self.stage, 0, (self.n * 4) as u64);
        self.queue.submit([enc.finish()]);
        let slice = self.stage.slice(..);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());
        let out = {
            let d = slice.get_mapped_range().expect("adam-dev readback");
            bytemuck::cast_slice::<u8, f32>(&d).to_vec()
        };
        self.stage.unmap();
        out
    }

    /// 梯度句柄：调用方要自己往里写（例如接 dW 的显存输出）时用。
    pub fn g_buffer(&self) -> &wgpu::Buffer {
        &self.g
    }

    /// `g ← src · s`（按行）之后直接走一步。`k` 是每行的宽度。
    ///
    /// 与 [`encode_step`] 的唯一区别是梯度从哪儿来：这条路径的 `src` 是 dW 内核的
    /// 输出缓冲，`dlat` 一次主机内存都不经过。
    pub fn encode_step_scaled(
        &mut self,
        enc: &mut wgpu::CommandEncoder,
        src: &wgpu::Buffer,
        s: &wgpu::Buffer,
        k: usize,
    ) {
        let p = RS {
            n: self.n,
            k: k as u32,
            _a: 0,
            _b: 0,
        };
        self.queue
            .write_buffer(&self.rs_prm, 0, bytemuck::bytes_of(&p));
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("row-scale"),
            layout: &self.rs_bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: self.rs_prm.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: src.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: s.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: self.g.as_entire_binding(),
                },
            ],
        });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("row-scale"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.rs_pipeline);
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(self.n.div_ceil(64), 1, 1);
        }
        // g was written by the row-scale dispatch.
        self.advance();
        self.encode_adam(enc);
    }

    fn advance(&mut self) {
        self.t += 1;
        let p = adam_params(self.n, self.t, self.lr, self.b1, self.b2, self.eps, self.wd);
        self.queue
            .write_buffer(&self.prm, 0, bytemuck::bytes_of(&p));
    }

    #[cfg(not(target_arch = "wasm32"))]
    pub(crate) fn pipeline(&self) -> &wgpu::ComputePipeline {
        &self.pipeline
    }
    #[cfg(not(target_arch = "wasm32"))]
    pub(crate) fn projection_bind(
        &self,
        layout: &wgpu::BindGroupLayout,
        dw: &wgpu::Buffer,
        scale: &wgpu::Buffer,
    ) -> wgpu::BindGroup {
        assert_eq!(dw.size(), self.n as u64 * 4);
        assert_eq!(dw.size() % scale.size(), 0);
        let entries: Vec<_> = [&self.prm, &self.w, dw, &self.m, &self.v, scale]
            .into_iter()
            .enumerate()
            .map(|(i, b)| wgpu::BindGroupEntry {
                binding: i as u32,
                resource: b.as_entire_binding(),
            })
            .collect();
        self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("projection-adam"),
            layout,
            entries: &entries,
        })
    }

    #[cfg(not(target_arch = "wasm32"))]
    pub(crate) fn encode_projection(
        &mut self,
        pass: &mut wgpu::ComputePass<'_>,
        bind: &wgpu::BindGroup,
    ) {
        self.advance();
        pass.set_bind_group(0, bind, &[]);
        pass.dispatch_workgroups(self.n.div_ceil(256), 1, 1);
    }
    pub fn reset(&mut self) {
        let zeros = vec![0u8; self.n as usize * 4];
        self.queue.write_buffer(&self.m, 0, &zeros);
        self.queue.write_buffer(&self.v, 0, &zeros);
        self.t = 0;
    }
}
pub(crate) fn adam_params(n: u32, step: u32, lr: f32, b1: f32, b2: f32, eps: f32, wd: f32) -> P {
    let t = step as f64;
    let bc2 = (1.0 - (b2 as f64).powf(t)).sqrt();
    P {
        n,
        lr,
        lr_eff: (lr as f64 * bc2 / (1.0 - (b1 as f64).powf(t))) as f32,
        b1,
        b2,
        eps: (eps as f64 * bc2) as f32,
        wd,
        _pad: 0.0,
    }
}
