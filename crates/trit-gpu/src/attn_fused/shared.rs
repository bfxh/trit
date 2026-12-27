//! `FusedAttn` 的构建拆分：自有缓冲（`new`）与复用 `AttnCore` 缓冲（`shared`）。
use std::borrow::Cow;

use super::{
    FUSED_MAX_SEQ, FusedAttn, FusedAttnConfig, Kernel, Params, storage_entry, uniform_entry,
};
use crate::matmul_wf32::Wf32Gpu;

/// 复用 `AttnCore` 的 q/k/v/p/o 缓冲（必须为紧凑或同 stride 布局）。
pub(super) struct Ext<'a> {
    pub(super) q: &'a wgpu::Buffer,
    pub(super) k: &'a wgpu::Buffer,
    pub(super) v: &'a wgpu::Buffer,
    pub(super) p: &'a wgpu::Buffer,
    pub(super) o: &'a wgpu::Buffer,
}

impl<'g> FusedAttn<'g> {
    /// 复用外部 q/k/v/p/o 缓冲；`s`/staging 为内部缓冲，反向仍读 `p`。
    pub fn shared(
        gpu: &'g Wf32Gpu,
        cfg: FusedAttnConfig,
        q: &wgpu::Buffer,
        k: &wgpu::Buffer,
        v: &wgpu::Buffer,
        p: &wgpu::Buffer,
        o: &wgpu::Buffer,
    ) -> Self {
        assert!(
            cfg.bh > 0 && cfg.seq > 0 && cfg.d > 0,
            "FusedAttn 维度必须 > 0"
        );
        assert!(
            cfg.seq <= FUSED_MAX_SEQ,
            "FusedAttn 要求 seq ≤ {FUSED_MAX_SEQ}"
        );
        let big = (cfg.bh - 1) * cfg.bh_stride + (cfg.seq - 1) * cfg.row_stride + cfg.d;
        let n2 = cfg.bh * cfg.seq * cfg.seq;
        for (name, b, need) in [
            ("q", q, big),
            ("k", k, big),
            ("v", v, big),
            ("p", p, n2),
            ("o", o, big),
        ] {
            assert!(
                (b.size() / 4) as usize >= need,
                "shared {name} 太小：{} < {need}",
                b.size() / 4
            );
        }
        let ext = Ext { q, k, v, p, o };
        Self::assemble(gpu, cfg, Some(ext))
    }

    pub(super) fn assemble(gpu: &'g Wf32Gpu, cfg: FusedAttnConfig, ext: Option<Ext<'_>>) -> Self {
        assert!(
            cfg.bh > 0 && cfg.seq > 0 && cfg.d > 0,
            "FusedAttn 维度必须 > 0"
        );
        assert!(
            cfg.seq <= FUSED_MAX_SEQ,
            "FusedAttn 要求 seq ≤ {FUSED_MAX_SEQ}"
        );
        assert!(cfg.row_stride >= cfg.d, "row_stride 不能小于 d");
        assert!(
            cfg.bh_stride >= cfg.seq * cfg.row_stride,
            "bh_stride 不能重叠"
        );
        let device = &gpu.device;
        let queue = &gpu.queue;
        let big = (cfg.bh - 1) * cfg.bh_stride + (cfg.seq - 1) * cfg.row_stride + cfg.d;
        let n2 = cfg.bh * cfg.seq * cfg.seq;
        let us = wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_SRC
            | wgpu::BufferUsages::COPY_DST;
        let mk = |label: &str, len: usize, usage: wgpu::BufferUsages| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: ((len * 4).max(4)) as u64,
                usage,
                mapped_at_creation: false,
            })
        };
        let (q, k, v, p, o) = match ext {
            Some(e) => (
                e.q.clone(),
                e.k.clone(),
                e.v.clone(),
                e.p.clone(),
                e.o.clone(),
            ),
            None => (
                mk("fa-q", big, us),
                mk("fa-k", big, us),
                mk("fa-v", big, us),
                mk("fa-p", n2, us),
                mk("fa-o", big, us),
            ),
        };
        let s = mk("fa-s", n2, us);
        let read = wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST;
        let staging_p = mk("fa-stage-p", n2, read);
        let staging_o = mk("fa-stage-o", big, read);
        let params = mk(
            "fa-params",
            12,
            wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        );
        let pv = Params {
            bh: cfg.bh as u32,
            seq: cfg.seq as u32,
            d: cfg.d as u32,
            causal: u32::from(cfg.causal),
            row_stride: cfg.row_stride as u32,
            bh_stride: cfg.bh_stride as u32,
            pad0: 0,
            pad1: 0,
            scale: cfg.scale,
            pad2: 0.0,
            pad3: 0.0,
            pad4: 0.0,
        };
        queue.write_buffer(&params, 0, bytemuck::bytes_of(&pv));

        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("attn-fused"),
            source: wgpu::ShaderSource::Wgsl(Cow::Borrowed(include_str!("../attn_fused.wgsl"))),
        });
        let kernel =
            |name: &str, entries: &[wgpu::BindGroupLayoutEntry], res: &[(u32, &wgpu::Buffer)]| {
                let bgl = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
                    label: Some(name),
                    entries,
                });
                let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                    label: Some(name),
                    bind_group_layouts: &[Some(&bgl)],
                    immediate_size: 0,
                });
                let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                    label: Some(name),
                    layout: Some(&layout),
                    module: &module,
                    entry_point: Some(name),
                    compilation_options: Default::default(),
                    cache: None,
                });
                let bg_entries: Vec<wgpu::BindGroupEntry<'_>> = res
                    .iter()
                    .map(|(b, buf)| wgpu::BindGroupEntry {
                        binding: *b,
                        resource: buf.as_entire_binding(),
                    })
                    .collect();
                let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some(name),
                    layout: &bgl,
                    entries: &bg_entries,
                });
                Kernel { pipeline, bind }
            };
        let k_score_softmax = kernel(
            "score_softmax",
            &[
                uniform_entry(0),
                storage_entry(1, true),
                storage_entry(2, true),
                storage_entry(4, false),
            ],
            &[(0, &params), (1, &q), (2, &k), (4, &p)],
        );
        let k_out_from_p = kernel(
            "out_from_p",
            &[
                uniform_entry(0),
                storage_entry(3, true),
                storage_entry(4, false),
                storage_entry(5, false),
            ],
            &[(0, &params), (3, &v), (4, &p), (5, &o)],
        );
        let k_softmax_out = kernel(
            "softmax_out",
            &[
                uniform_entry(0),
                storage_entry(3, true),
                storage_entry(5, false),
                storage_entry(6, false),
            ],
            &[(0, &params), (3, &v), (5, &o), (6, &s)],
        );
        let tiled = super::tiled::TiledKernels::new(gpu, cfg, &params, [&q, &k, &v, &p, &o]);
        Self {
            gpu,
            cfg,
            k_score_softmax,
            k_out_from_p,
            k_softmax_out,
            tiled,
            q,
            k,
            v,
            p,
            o,
            s,
            staging_p,
            staging_o,
        }
    }
}
