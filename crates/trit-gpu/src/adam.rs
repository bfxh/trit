//! AdamW 更新器：`m`/`v` 常驻显存，`w` 仍以主机为权威。
//!
//! 为什么不让 `w` 也常驻：训练栈现在全部靠「主机侧改一个数、重跑前向、看 loss 变多少」
//! 来验梯度（FD 校验），主机权威是这个验证方式的前提。所以这里只把**不必回读**的
//! `m`/`v` 留在显存，每步上传 `w` 和 `g`、回读新 `w`。等 Adam 接进真实训练循环后，
//! 谁权威的问题再按那时的需要重新定。

use bytemuck::{Pod, Zeroable};

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct P {
    n: u32,
    lr: f32,
    lr_eff: f32,
    b1: f32,
    b2: f32,
    eps: f32,
    wd: f32,
    _pad: f32,
}

pub struct Adam {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pipeline: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    prm: wgpu::Buffer,
    bw: wgpu::Buffer,
    bg: wgpu::Buffer,
    bm: wgpu::Buffer,
    bv: wgpu::Buffer,
    stage: wgpu::Buffer,
    n: u32,
    t: u32,
    pub lr: f32,
    pub b1: f32,
    pub b2: f32,
    pub eps: f32,
    pub wd: f32,
}

fn sbuf(device: &wgpu::Device, n: usize, label: &str) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor {
        label: Some(label),
        size: (n * 4) as u64,
        usage: wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_DST
            | wgpu::BufferUsages::COPY_SRC,
        mapped_at_creation: false,
    })
}

impl Adam {
    #[allow(clippy::too_many_arguments)]
    pub fn new(
        device: &wgpu::Device,
        queue: &wgpu::Queue,
        n: usize,
        lr: f32,
        b1: f32,
        b2: f32,
        eps: f32,
        wd: f32,
    ) -> Option<Self> {
        let sm = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("adam"),
            source: wgpu::ShaderSource::Wgsl(include_str!("adam.wgsl").into()),
        });

        let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("adam"),
            entries: &[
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
                        ty: wgpu::BufferBindingType::Storage { read_only: false },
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
                wgpu::BindGroupLayoutEntry {
                    binding: 4,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Storage { read_only: false },
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                },
            ],
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("adam"),
            bind_group_layouts: &[Some(&bgl)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("adam"),
            layout: Some(&layout),
            module: &sm,
            entry_point: Some("adam_step"),
            compilation_options: Default::default(),
            cache: None,
        });

        let prm = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-prm"),
            size: std::mem::size_of::<P>() as u64,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let bw = sbuf(device, n, "adam-w");
        let bg = sbuf(device, n, "adam-g");
        let bm = sbuf(device, n, "adam-m");
        let bv = sbuf(device, n, "adam-v");
        let stage = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-stage"),
            size: (n * 4) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });

        // m / v 清零，之后只在显存里滚动
        let zeros = vec![0u8; n * 4];
        queue.write_buffer(&bm, 0, &zeros);
        queue.write_buffer(&bv, 0, &zeros);

        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("adam"),
            layout: &bgl,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: prm.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: bw.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: bg.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: bm.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: bv.as_entire_binding(),
                },
            ],
        });

        Some(Self {
            device: device.clone(),
            queue: queue.clone(),
            pipeline,
            bind,
            prm,
            bw,
            bg,
            bm,
            bv,
            stage,
            n: n as u32,
            t: 0,
            lr,
            b1,
            b2,
            eps,
            wd,
        })
    }

    pub fn len(&self) -> usize {
        self.n as usize
    }

    pub fn is_empty(&self) -> bool {
        self.n == 0
    }

    /// 已走过的步数，也就是 bias correction 用的 `t`。
    pub fn step_count(&self) -> u32 {
        self.t
    }

    /// 把 `m`/`v` 清零并重置步数——换一组参数训练时用。
    pub fn reset(&mut self) {
        let zeros = vec![0u8; self.n as usize * 4];
        self.queue.write_buffer(&self.bm, 0, &zeros);
        self.queue.write_buffer(&self.bv, 0, &zeros);
        self.t = 0;
    }

    /// 走一步。`w` 是当前值，`g` 是它的梯度，返回更新后的 `w`。
    pub fn step(&mut self, w: &[f32], g: &[f32]) -> Vec<f32> {
        assert_eq!(w.len(), self.n as usize, "w 长度不符");
        assert_eq!(g.len(), self.n as usize, "g 长度不符");

        self.t += 1;
        let t = self.t as f64;
        let b1 = self.b1 as f64;
        let b2 = self.b2 as f64;
        // 偏置修正折进学习率和 eps：
        //   lr_eff  = lr * sqrt(1-b2^t) / (1-b1^t)
        //   eps_eff = eps * sqrt(1-b2^t)
        // 这样 w -= lr_eff*m/(sqrt(v)+eps_eff) 与 PyTorch AdamW 的
        //   w -= (lr/(1-b1^t))*m/(sqrt(v)/sqrt(1-b2^t) + eps)
        // 代数上完全一致，可以拿 PyTorch 的写法做独立校验。
        let bc2 = (1.0 - b2.powf(t)).sqrt();
        let lr_eff = self.lr as f64 * bc2 / (1.0 - b1.powf(t));
        let eps_eff = self.eps as f64 * bc2;

        let p = P {
            n: self.n,
            lr: self.lr,
            lr_eff: lr_eff as f32,
            b1: self.b1,
            b2: self.b2,
            eps: eps_eff as f32,
            wd: self.wd,
            _pad: 0.0,
        };

        self.queue
            .write_buffer(&self.prm, 0, bytemuck::bytes_of(&p));
        self.queue
            .write_buffer(&self.bw, 0, bytemuck::cast_slice(w));
        self.queue
            .write_buffer(&self.bg, 0, bytemuck::cast_slice(g));

        let groups = self.n.div_ceil(256);
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor {
                label: Some("adam"),
            });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("adam"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &self.bind, &[]);
            pass.dispatch_workgroups(groups, 1, 1);
        }
        enc.copy_buffer_to_buffer(&self.bw, 0, &self.stage, 0, (self.n * 4) as u64);
        self.queue.submit(Some(enc.finish()));

        let slice = self.stage.slice(..);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());
        let out = {
            let v = slice.get_mapped_range().expect("adam readback");
            bytemuck::cast_slice::<u8, f32>(&v).to_vec()
        };
        self.stage.unmap();
        out
    }

    /// 回读 `m`（测试用，正常训练不需要）。
    pub fn read_m(&self) -> Vec<f32> {
        self.read_any(&self.bm)
    }

    /// 回读 `v`（测试用）。
    pub fn read_v(&self) -> Vec<f32> {
        self.read_any(&self.bv)
    }

    fn read_any(&self, b: &wgpu::Buffer) -> Vec<f32> {
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(b, 0, &self.stage, 0, (self.n * 4) as u64);
        self.queue.submit(Some(enc.finish()));
        let slice = self.stage.slice(..);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());
        let out = {
            let v = slice.get_mapped_range().expect("adam readback");
            bytemuck::cast_slice::<u8, f32>(&v).to_vec()
        };
        self.stage.unmap();
        out
    }
}
