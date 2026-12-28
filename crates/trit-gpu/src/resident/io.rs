//! 常驻前向 host 数据通路：带 tape 的读回与推导。

use super::Graph;
use crate::block::{Block, Cfg, Params};
#[path = "io_out.rs"]
mod out;

impl Block<'_> {
    pub(super) fn resident_into(
        &self,
        x: &[f32],
        p: &Params,
        tape: bool,
        mut into: Option<&mut Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        let weights = [&p.wq, &p.wk, &p.wv, &p.wo, &p.w1, &p.w3];
        let Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            ..
        } = self.cfg;
        let dev = self.gpu.device();
        let max = dev.limits().max_compute_workgroups_per_dimension as usize;
        let bytes = 4u64 * t as u64 * (11 * d + 2 * f) as u64;
        if (t * d.max(f).div_ceil(32) * 32).div_ceil(128) > max
            || (tape && bytes > dev.limits().max_buffer_size)
        {
            return None;
        }
        for (s, w) in self.proj.iter().zip(weights) {
            if w.lat_dev.is_none() || s.shape != (w.out, w.in_) || w.s.len() != w.out {
                return None;
            }
        }
        assert_eq!(x.len(), t * d);
        let graph = self.graph.get_or_init(|| Graph::new(self));
        #[cfg(not(target_arch = "wasm32"))]
        if let Some(out) = graph.raw_forward(self, weights, p, x, tape, into.as_deref_mut()) {
            return Some(out);
        }
        graph.sync(self.gpu.queue(), self, weights, p, x);
        let mut enc = dev.create_command_encoder(&Default::default());
        let plans: [_; 6] = std::array::from_fn(|i| &self.proj[i].fwd);
        self.encode_graph(
            &mut enc,
            weights.map(|w| {
                let dl = w.lat_dev.as_ref().unwrap();
                (&dl.lat, &dl.s)
            }),
            tape,
            true,
        );
        let all = [
            &self.ln1.y,
            plans[0].out_buffer(),
            plans[1].out_buffer(),
            plans[2].out_buffer(),
            &self.attn.dq,
            plans[3].out_buffer(),
            &self.ln2.x,
            &self.ln2.y,
            plans[4].out_buffer(),
            self.proj[5].bwd.out_buffer(),
            plans[5].out_buffer(),
            &self.attn.dk,
            &self.ln1.x,
        ];
        let tensors = if tape { &all[..] } else { &all[12..] };
        let stage = if tape {
            graph.full.get_or_init(|| {
                dev.create_buffer(&wgpu::BufferDescriptor {
                    label: Some("forward-tape"),
                    size: bytes,
                    usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
                    mapped_at_creation: false,
                })
            })
        } else {
            &self.ln1.stage
        };
        let mut end = 0;
        for buf in tensors {
            enc.copy_buffer_to_buffer(buf, 0, stage, end, buf.size());
            end += buf.size();
        }
        let ready = std::sync::Arc::new(std::sync::atomic::AtomicBool::new(false));
        let flag = std::sync::Arc::clone(&ready);
        enc.map_buffer_on_submit(stage, wgpu::MapMode::Read, ..end, move |_| {
            flag.store(true, std::sync::atomic::Ordering::Release);
        });
        let sub = self.gpu.queue().submit([enc.finish()]);
        super::poll::wait_ready(dev, sub, &ready).expect("forward poll");
        let view = stage.slice(..end).get_mapped_range().expect("forward map");
        if let Some(dst) = into {
            dst.clear();
            dst.extend_from_slice(bytemuck::cast_slice(&view));
            drop(view);
            stage.unmap();
            return Some(Vec::new());
        }
        let data = bytemuck::cast_slice::<u8, f32>(&view);
        let out = out::unpack(tensors, data);
        drop(view);
        stage.unmap();
        Some(out)
    }
}
