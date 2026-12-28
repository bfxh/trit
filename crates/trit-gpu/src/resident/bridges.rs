//! 常驻前向的桥接管线与四步 `steps` 绑定（从 graph.rs 拆出，腾出行数预算）。

use crate::block::{Block, Cfg};
use wgpu::util::DeviceExt;
use wgpu::{BindGroup, Buffer, ComputePipeline};

pub(super) fn build(
    b: &Block<'_>,
    scales: &[Buffer],
) -> (ComputePipeline, [(BindGroup, BindGroup, u32); 4]) {
    let dev = b.gpu.device();
    let Cfg {
        tokens: t,
        d_model: d,
        d_ff: f,
        ..
    } = b.cfg;
    let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("block-bridges"),
        source: wgpu::ShaderSource::Wgsl(include_str!("../resident.wgsl").into()),
    });
    let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: Some("bridge"),
        layout: None,
        module: &shader,
        entry_point: Some("main"),
        compilation_options: Default::default(),
        cache: None,
    });
    let layout = pipe.get_bind_group_layout(0);
    let saved_dummy = dev.create_buffer(&wgpu::BufferDescriptor {
        label: Some("bridge-no-save"),
        size: 256,
        usage: wgpu::BufferUsages::STORAGE,
        mapped_at_creation: false,
    });
    let make = |op: u32,
                width: usize,
                src: &Buffer,
                dst: &Buffer,
                scale: &Buffer,
                skip: &Buffer,
                save: Option<&Buffer>| {
        let bind = |op: u32| {
            let dims = [t as u32, width as u32, b.cfg.dh() as u32, op];
            let shape = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("block-shape"),
                contents: bytemuck::cast_slice(&dims),
                usage: wgpu::BufferUsages::UNIFORM,
            });
            let bufs = [&shape, src, dst, scale, skip, save.unwrap_or(&saved_dummy)];
            let entries: Vec<_> = bufs
                .into_iter()
                .enumerate()
                .map(|(i, buf)| wgpu::BindGroupEntry {
                    binding: i as u32,
                    resource: buf.as_entire_binding(),
                })
                .collect();
            dev.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("bridge"),
                layout: &layout,
                entries: &entries,
            })
        };
        let pitch = if op.is_multiple_of(2) {
            width.div_ceil(32) * 32
        } else {
            width
        };
        let save_bind = bind(if save.is_some() { op } else { op | 16 });
        let lean_bind = bind(op | 16);
        (save_bind, lean_bind, (pitch * t).div_ceil(128) as u32)
    };
    let [_, _, _, o, w1, w3] = std::array::from_fn(|i| &b.proj[i]);
    let steps = [
        make(
            2,
            d,
            &b.attn.o,
            o.fwd.b_buffer(),
            &scales[3],
            &b.ln1.x,
            Some(&b.attn.dq),
        ),
        make(
            3,
            d,
            o.fwd.out_buffer(),
            &b.ln2.x,
            &scales[3],
            &b.ln1.x,
            None,
        ),
        make(
            4,
            f,
            w1.fwd.out_buffer(),
            w3.fwd.b_buffer(),
            &scales[4],
            &b.ln2.x,
            Some(w3.bwd.out_buffer()),
        ),
        make(
            3,
            d,
            w3.fwd.out_buffer(),
            &b.ln1.x,
            &scales[5],
            &b.ln2.x,
            Some(&b.attn.dk),
        ),
    ];
    (pipe, steps)
}
