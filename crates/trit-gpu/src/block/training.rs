//! Device-side backward bridges. All bindings are fixed for the window.
use super::Block;
use wgpu::{Buffer, CommandEncoder, ComputePipeline, util::DeviceExt};

struct Dispatch {
    pipe: ComputePipeline,
    bind: wgpu::BindGroup,
    groups: u32,
}
impl Dispatch {
    fn run(&self, enc: &mut CommandEncoder) {
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.groups, 1, 1);
    }
}
mod stats;
pub(crate) struct Training {
    target: Buffer,
    loss: Buffer,
    mse: Dispatch,
    project: [Dispatch; 6],
    compact: [Dispatch; 2],
    ln2: Dispatch,
    heads: Dispatch,
    ln1: Dispatch,
    pub(crate) ds: [Buffer; 6],
}
impl Training {
    pub(crate) fn new(b: &Block<'_>) -> Self {
        let dev = b.gpu.device();
        let (t, d, f) = (b.cfg.tokens, b.cfg.d_model, b.cfg.d_ff);
        let max = dev.limits().max_compute_workgroups_per_dimension as usize;
        assert!(
            (t * d.max(f).div_ceil(32) * 32).div_ceil(128) <= max && d.max(f).div_ceil(64) <= max
        );
        let storage = |label, n: usize| {
            dev.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: (4 * n) as u64,
                usage: wgpu::BufferUsages::STORAGE
                    | wgpu::BufferUsages::COPY_SRC
                    | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            })
        };
        let module = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("training"),
            source: wgpu::ShaderSource::Wgsl(include_str!("training.wgsl").into()),
        });
        let pipe = |entry| {
            dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(entry),
                layout: None,
                module: &module,
                entry_point: Some(entry),
                compilation_options: Default::default(),
                cache: None,
            })
        };
        let make = |pipe: &ComputePipeline,
                    width: usize,
                    op: u32,
                    groups: usize,
                    bindings: &[(u32, &Buffer)]| {
            let dims = [t as u32, width as u32, b.cfg.dh() as u32, op];
            let shape = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("training-shape"),
                contents: bytemuck::cast_slice(&dims),
                usage: wgpu::BufferUsages::UNIFORM,
            });
            let mut entries = vec![wgpu::BindGroupEntry {
                binding: 0,
                resource: shape.as_entire_binding(),
            }];
            entries.extend(bindings.iter().map(|&(binding, buf)| wgpu::BindGroupEntry {
                binding,
                resource: buf.as_entire_binding(),
            }));
            let bind = dev.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("training"),
                layout: &pipe.get_bind_group_layout(0),
                entries: &entries,
            });
            Dispatch {
                pipe: pipe.clone(),
                bind,
                groups: groups as u32,
            }
        };
        let target = storage("target", t * d);
        let loss = storage("loss", 1);
        // dk holds the dead FFN snapshot. dy's last consumer is O, before dK.
        let dy = &b.attn.dk;
        let mse = make(
            &pipe("mse"),
            d,
            0,
            1,
            &[(1, &b.ln1.x), (2, &target), (5, dy), (7, &loss)],
        );
        let back: [_; 6] = std::array::from_fn(|i| b.proj[i].bwd.out_buffer());
        let grad = [&b.attn.dq, &b.attn.dk, &b.attn.dv, dy, back[5], dy];
        let relu = b.proj[5].fwd.b_buffer();
        let ds = std::array::from_fn(|i| storage("ds", b.proj[i].shape.0));
        let projection = pipe("project");
        let project = std::array::from_fn(|i| {
            let s = &b.proj[i];
            let width = s.shape.0;
            let aux = if i == 4 { relu } else { &b.ln2.dx };
            make(
                &projection,
                width,
                i as u32,
                width.div_ceil(64),
                &[
                    (1, grad[i]),
                    (2, s.fwd.out_buffer()),
                    (3, &b.graph_scales()[i]),
                    (4, aux),
                    (5, b.dw_jobs[i].plan.a_buffer()),
                    (6, s.bwd.b_buffer()),
                    (7, &ds[i]),
                ],
            )
        });
        let order = pipe("reorder");
        let shuffle = |op, width: usize, src: &Buffer, dst: &Buffer| {
            make(
                &order,
                width,
                op,
                (t * width).div_ceil(128),
                &[(1, src), (2, back[1]), (3, back[2]), (5, dst)],
            )
        };
        let compact = [
            shuffle(0, d, b.proj[3].fwd.b_buffer(), b.dw_jobs[3].plan.b_buffer()),
            shuffle(0, f, relu, b.dw_jobs[5].plan.b_buffer()),
        ];
        let ln2 = shuffle(1, d, back[4], &b.ln2.dy);
        let heads = shuffle(2, d, back[3], &b.attn.do_);
        let ln1 = shuffle(3, d, back[0], &b.ln1.dy);
        Self {
            target,
            loss,
            mse,
            project,
            compact,
            ln2,
            heads,
            ln1,
            ds,
        }
    }
    pub(crate) fn encode(
        &self,
        b: &Block<'_>,
        enc: &mut CommandEncoder,
        weights: [(&Buffer, &Buffer); 6],
        x: &[f32],
        target: &[f32],
        stage: &Buffer,
    ) {
        let queue = b.gpu.queue();
        queue.write_buffer(&b.ln1.x, 0, bytemuck::cast_slice(x));
        queue.write_buffer(&self.target, 0, bytemuck::cast_slice(target));
        for ((_, s), dst) in weights.iter().zip(b.graph_scales()) {
            enc.copy_buffer_to_buffer(s, 0, dst, 0, dst.size());
        }
        b.encode_graph(enc, weights);
        self.mse.run(enc);
        enc.copy_buffer_to_buffer(&self.loss, 0, stage, 0, 4);
        let project = |i: usize, enc: &mut CommandEncoder| {
            self.project[i].run(enc);
            b.proj[i].bwd.encode_run(enc);
            let dst = b.dw_jobs[i].plan.b_buffer();
            match i {
                3 => self.compact[0].run(enc),
                5 => self.compact[1].run(enc),
                _ => enc.copy_buffer_to_buffer(
                    if i == 4 { &b.ln2.y } else { &b.ln1.y },
                    0,
                    dst,
                    0,
                    dst.size(),
                ),
            }
            b.encode_dw_only(enc, i);
        };
        project(5, enc);
        project(4, enc);
        self.ln2.run(enc);
        b.ln2.encode_backward(enc, true);
        project(3, enc);
        self.heads.run(enc);
        b.attn.encode_backward(enc);
        for i in 0..3 {
            project(i, enc);
        }
        self.ln1.run(enc);
        b.ln1.encode_backward(enc, false);
        b.begin_step();
    }
}
impl Block<'_> {
    pub(crate) fn ln_states(&self) -> [(&Buffer, &Buffer); 4] {
        [
            (&self.ln1.gain, &self.ln1.dgamma),
            (&self.ln1.bias, &self.ln1.dbeta),
            (&self.ln2.gain, &self.ln2.dgamma),
            (&self.ln2.bias, &self.ln2.dbeta),
        ]
    }
}
