//! `LnProjPack` 构建：自有缓冲（`new`）与复用 LayerNorm / Wf32Plan 缓冲（`shared`）。
use super::{EPS, LnProjPack, Params};
use crate::matmul_wf32::Wf32Gpu;
use std::borrow::Cow;
/// 复用的外部缓冲集合（LayerNorm 的 x/gain/bias/xh/rstd/y + Wf32Plan 的 b_buffer）。
pub(super) struct Ext<'a> {
    pub(super) x: &'a wgpu::Buffer,
    pub(super) gain: &'a wgpu::Buffer,
    pub(super) bias: &'a wgpu::Buffer,
    pub(super) xh: &'a wgpu::Buffer,
    pub(super) rstd: &'a wgpu::Buffer,
    pub(super) y: &'a wgpu::Buffer,
    pub(super) bcol: &'a wgpu::Buffer,
}
impl<'g> LnProjPack<'g> {
    /// 复用外部分配的缓冲：前向直接写进 LayerNorm 的 `y/xh/rstd` 与投影计划的激活缓冲。
    #[allow(clippy::too_many_arguments)]
    pub fn shared(
        gpu: &'g Wf32Gpu,
        rows: usize,
        d: usize,
        x: &wgpu::Buffer,
        gain: &wgpu::Buffer,
        bias: &wgpu::Buffer,
        xh: &wgpu::Buffer,
        rstd: &wgpu::Buffer,
        y: &wgpu::Buffer,
        bcol: &wgpu::Buffer,
    ) -> Self {
        assert!(rows > 0 && d > 0, "LnProjPack 维度必须 > 0");
        let kpad = d.div_ceil(32) * 32;
        let f32s = |buf: &wgpu::Buffer| (buf.size() / 4) as usize;
        assert!(f32s(x) >= rows * d, "shared x 太小");
        assert!(f32s(gain) >= d && f32s(bias) >= d, "shared gain/bias 太小");
        assert!(f32s(xh) >= rows * d, "shared xh 太小");
        assert!(f32s(rstd) >= rows, "shared rstd 太小");
        assert!(f32s(y) >= rows * d, "shared y 太小");
        assert!(f32s(bcol) >= rows * kpad, "shared bcol 太小");
        let ext = Ext {
            x,
            gain,
            bias,
            xh,
            rstd,
            y,
            bcol,
        };
        Self::assemble(gpu, rows, d, Some(ext))
    }
    pub(super) fn assemble(gpu: &'g Wf32Gpu, rows: usize, d: usize, ext: Option<Ext<'_>>) -> Self {
        assert!(rows > 0 && d > 0, "LnProjPack 维度必须 > 0");
        let (device, queue) = (&gpu.device, &gpu.queue);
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
        let (x, gain, bias, xh, rstd, y, bcol) = match ext {
            Some(e) => (
                e.x.clone(),
                e.gain.clone(),
                e.bias.clone(),
                e.xh.clone(),
                e.rstd.clone(),
                e.y.clone(),
                e.bcol.clone(),
            ),
            None => (
                mk("lnp-x", rows * d),
                mk("lnp-gain", d),
                mk("lnp-bias", d),
                mk("lnp-xh", rows * d),
                mk("lnp-rstd", rows),
                mk("lnp-y", rows * d),
                mk("lnp-bcol", rows * kpad),
            ),
        };
        let staging = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("lnp-stage"),
            size: ((rows * (d + kpad) * 4).max(4)) as u64,
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let mk_params = |flags: u32| {
            let buf = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("lnp-p"),
                size: 32,
                usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            });
            queue.write_buffer(
                &buf,
                0,
                bytemuck::bytes_of(&Params {
                    rows: rows as u32,
                    d: d as u32,
                    kpad: kpad as u32,
                    pad0: flags,
                    eps: EPS,
                    pad1: 0.0,
                    pad2: 0.0,
                    pad3: 0.0,
                }),
            );
            buf
        };
        let (params, params_min) = (mk_params(1), mk_params(0));
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("ln-proj"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("../ln_proj.wgsl"))),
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
            super::storage(1, true),
            super::storage(2, true),
            super::storage(3, true),
            super::storage(4, false),
            super::storage(5, false),
            super::storage(6, false),
            super::storage(7, false),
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
        let bind_with = |pb: &wgpu::Buffer| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("ln-proj"),
                layout: &bgl,
                entries: &[
                    wgpu::BindGroupEntry {
                        binding: 0,
                        resource: pb.as_entire_binding(),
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
            })
        };
        let bind = bind_with(&params);
        let bind_min = bind_with(&params_min);
        Self {
            gpu,
            rows,
            d,
            kpad,
            pipeline,
            bind,
            bind_min,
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
}
