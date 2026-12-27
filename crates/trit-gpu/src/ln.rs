//! LayerNorm：对最后一维归一化，带可学的 gain / bias，前向 + 反向。
//!
//! 三个内核，都是"一行一线程"或"一列一线程"：
//! - `ln_fwd`：行内求 mean/var → 写 `rstd`、`xh`、`y`；
//! - `ln_bwd_dx`：行内归约出 `dvar`/`dmu` → 写 `dx`；
//! - `ln_bwd_param`：一列一线程跨行累加 `dgamma`/`dbeta`。
//!
//! 布局约定：`x/y/xh/dx` 是 `[rows][d]`，`gain/bias/dgamma/dbeta` 是 `[d]`，`rstd` 是 `[rows]`。
//! 这里不做 stride——LayerNorm 的输入永远是紧凑的激活张量，需要切片时上游先摆好。

use bytemuck::{Pod, Zeroable};
use std::borrow::Cow;

#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct LnParams {
    rows: u32,
    d: u32,
    _p0: u32,
    _p1: u32,
    eps: f32,
    _p2: f32,
    _p3: f32,
    _p4: f32,
}

const SHADER: &str = include_str!("ln.wgsl");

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
    wg: usize,
}

/// 缓冲字段有一半只用于「持有生命周期」，shader 直接用，所以整体放行 dead_code。
#[allow(dead_code)]
pub struct LayerNorm<'g> {
    device: &'g wgpu::Device,
    queue: &'g wgpu::Queue,
    rows: usize,
    d: usize,
    k_fwd: Kernel,
    k_dx: Kernel,
    k_param: Kernel,
    params: wgpu::Buffer,
    pub(crate) x: wgpu::Buffer,
    pub(crate) gain: wgpu::Buffer,
    pub(crate) bias: wgpu::Buffer,
    pub(crate) xh: wgpu::Buffer,
    pub(crate) rstd: wgpu::Buffer,
    pub(crate) y: wgpu::Buffer,
    pub(crate) dy: wgpu::Buffer,
    pub(crate) dx: wgpu::Buffer,
    pub(crate) dgamma: wgpu::Buffer,
    pub(crate) dbeta: wgpu::Buffer,
    /// 常驻回读缓冲：每次 `create_buffer` 是一笔驱动分配，前向两次 LN 就要付两次。
    pub(crate) stage: wgpu::Buffer,
}

impl<'g> LayerNorm<'g> {
    pub fn new(device: &'g wgpu::Device, queue: &'g wgpu::Queue, rows: usize, d: usize) -> Self {
        assert!(rows > 0 && d > 0);
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("ln"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(SHADER)),
        });

        let params = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("ln-p"),
            size: 32,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        queue.write_buffer(
            &params,
            0,
            bytemuck::bytes_of(&LnParams {
                rows: rows as u32,
                d: d as u32,
                _p0: 0,
                _p1: 0,
                eps: 1e-5,
                _p2: 0.0,
                _p3: 0.0,
                _p4: 0.0,
            }),
        );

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
        let n = rows * d;
        let x = mk("ln-x", n);
        let xh = mk("ln-xh", n);
        let y = mk("ln-y", n);
        let dy = mk("ln-dy", n);
        let dx = mk("ln-dx", n);
        let rstd = mk("ln-rstd", rows);
        let gain = mk("ln-gain", d);
        let bias = mk("ln-bias", d);
        let dgamma = mk("ln-dgamma", d);
        let dbeta = mk("ln-dbeta", d);
        let stage = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("ln-stage"),
            size: ((n + 2 * d) * 4) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });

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

        let k_fwd = build(
            "ln_fwd",
            &[
                (0, UN, &params),
                (1, RO, &x),
                (2, RO, &gain),
                (3, RO, &bias),
                (4, RW, &xh),
                (5, RW, &rstd),
                (6, RW, &y),
            ],
        );
        let k_dx = build(
            "ln_bwd_dx",
            &[
                (0, UN, &params),
                (2, RO, &gain),
                (4, RW, &xh),
                (5, RW, &rstd),
                (7, RO, &dy),
                (8, RW, &dx),
            ],
        );
        let k_param = build(
            "ln_bwd_param",
            &[
                (0, UN, &params),
                (4, RW, &xh),
                (7, RO, &dy),
                (9, RW, &dgamma),
                (10, RW, &dbeta),
            ],
        );

        Self {
            device,
            queue,
            rows,
            d,
            k_fwd,
            k_dx,
            k_param,
            params,
            x,
            gain,
            bias,
            xh,
            rstd,
            y,
            dy,
            dx,
            dgamma,
            dbeta,
            stage,
        }
    }

    pub fn shape(&self) -> (usize, usize) {
        (self.rows, self.d)
    }

    /// 直接按工作组数派发（`ln_fwd` 一行一个工作组）。
    fn dispatch_groups(&self, enc: &mut wgpu::CommandEncoder, k: &Kernel, groups: usize) {
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&k.pipe);
        pass.set_bind_group(0, &k.bg, &[]);
        pass.dispatch_workgroups(groups as u32, 1, 1);
    }

    fn dispatch(&self, enc: &mut wgpu::CommandEncoder, k: &Kernel, threads: usize) {
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&k.pipe);
        pass.set_bind_group(0, &k.bg, &[]);
        pass.dispatch_workgroups(threads.div_ceil(k.wg) as u32, 1, 1);
    }

    /// 等常驻 `stage` 的前 `total` 个 f32 就绪并读回。**一次 map、一次 poll。**
    fn take(&self, total: usize) -> Vec<f32> {
        let slice = self.stage.slice(..(total * 4) as u64);
        slice.map_async(wgpu::MapMode::Read, |_| {});
        self.device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll ln");
        let out = {
            let data = slice.get_mapped_range().expect("map ln");
            bytemuck::cast_slice::<u8, f32>(&data[..]).to_vec()
        };
        self.stage.unmap();
        out
    }

    fn read(&self, buf: &wgpu::Buffer, len: usize) -> Vec<f32> {
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(buf, 0, &self.stage, 0, (len * 4) as u64);
        self.queue.submit(Some(enc.finish()));
        self.take(len)
    }

    /// `y = (x − mean)·rstd·gain + bias`。一次 encoder、一次提交、一次同步。
    pub fn forward(&self, x: &[f32], gain: &[f32], bias: &[f32]) -> Vec<f32> {
        let n = self.rows * self.d;
        assert_eq!(x.len(), n);
        self.queue.write_buffer(&self.x, 0, bytemuck::cast_slice(x));
        let mut enc = self.device.create_command_encoder(&Default::default());
        self.encode_forward(&mut enc, gain, bias);
        enc.copy_buffer_to_buffer(&self.y, 0, &self.stage, 0, (n * 4) as u64);
        self.queue.submit(Some(enc.finish()));
        self.take(n)
    }

    pub(crate) fn encode_forward(
        &self,
        enc: &mut wgpu::CommandEncoder,
        gain: &[f32],
        bias: &[f32],
    ) {
        self.load_params(gain, bias);
        self.encode_loaded(enc);
    }
    pub(crate) fn load_params(&self, gain: &[f32], bias: &[f32]) {
        assert_eq!(gain.len(), self.d);
        assert_eq!(bias.len(), self.d);
        self.queue
            .write_buffer(&self.gain, 0, bytemuck::cast_slice(gain));
        self.queue
            .write_buffer(&self.bias, 0, bytemuck::cast_slice(bias));
    }

    pub(crate) fn encode_loaded(&self, enc: &mut wgpu::CommandEncoder) {
        self.dispatch_groups(enc, &self.k_fwd, self.rows);
    }

    pub(crate) fn encode_backward(&self, enc: &mut wgpu::CommandEncoder, need_dx: bool) {
        if need_dx {
            self.dispatch(enc, &self.k_dx, self.rows);
        }
        self.dispatch(enc, &self.k_param, self.d);
    }

    /// 归一化后的值（`xh`，未乘 gain），调试与对拍用。
    pub fn normed(&self) -> Vec<f32> {
        self.read(&self.xh, self.rows * self.d)
    }

    /// 反向：返回 `(dx, dgamma, dbeta)`。必须在同一次 `forward` 之后调用。
    pub fn backward(&self, dy: &[f32]) -> (Vec<f32>, Vec<f32>, Vec<f32>) {
        let n = self.rows * self.d;
        assert_eq!(dy.len(), n);
        self.queue
            .write_buffer(&self.dy, 0, bytemuck::cast_slice(dy));

        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        // dx 与 dgamma/dbeta 互不依赖，同一个 encoder 里连发。
        self.encode_backward(&mut enc, true);
        enc.copy_buffer_to_buffer(&self.dx, 0, &self.stage, 0, (n * 4) as u64);
        let d = self.d;
        enc.copy_buffer_to_buffer(&self.dgamma, 0, &self.stage, (n * 4) as u64, (d * 4) as u64);
        enc.copy_buffer_to_buffer(
            &self.dbeta,
            0,
            &self.stage,
            ((n + d) * 4) as u64,
            (d * 4) as u64,
        );
        self.queue.submit(Some(enc.finish()));

        let all = self.take(n + 2 * d);
        (
            all[..n].to_vec(),
            all[n..n + d].to_vec(),
            all[n + d..].to_vec(),
        )
    }
}
