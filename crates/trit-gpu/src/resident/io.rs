//! 常驻前向 host 数据通路：输出缓冲复用与 `infer_into`。

use super::{Block, Cfg, Graph, Params};

impl Block<'_> {
    /// 复用调用方输出缓冲的推理快路径：稳态不再为 256KB 输出分配/缺页。
    pub fn infer_into(&self, x: &[f32], p: &Params, out: &mut Vec<f32>) {
        if self.resident_into(x, p, false, Some(out)).is_some() {
            return;
        }
        *out = self.forward_impl(x, p, None).y;
    }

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
        enc.map_buffer_on_submit(stage, wgpu::MapMode::Read, ..end, |_| {});
        self.gpu.queue().submit([enc.finish()]);
        dev.poll(wgpu::PollType::wait_indefinitely())
            .expect("forward poll");
        let view = stage.slice(..end).get_mapped_range().expect("forward map");
        if let Some(dst) = into.take() {
            dst.clear();
            dst.extend_from_slice(bytemuck::cast_slice(&view));
            drop(view);
            stage.unmap();
            return Some(Vec::new());
        }
        let mut data = bytemuck::cast_slice::<u8, f32>(&view);
        let out = tensors
            .iter()
            .map(|buf| {
                let (v, rest) = data.split_at((buf.size() / 4) as usize);
                data = rest;
                v.to_vec()
            })
            .collect();
        drop(view);
        stage.unmap();
        Some(out)
    }
}
