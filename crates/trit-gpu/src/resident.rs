use super::{Block, Cfg, Fwd, Params};
use wgpu::{Buffer, CommandEncoder};
#[path = "resident/graph.rs"]
mod graph;
pub(crate) use graph::Graph;
impl Block<'_> {
    /// 只取最终输出；与 forward 一样会替换上一次前向的设备状态。
    pub fn infer(&self, x: &[f32], p: &Params) -> Vec<f32> {
        self.resident(x, p, false)
            .map(|mut v| v.pop().unwrap())
            .unwrap_or_else(|| self.forward_impl(x, p, None).y)
    }
    pub(super) fn resident_forward(&self, x: &[f32], p: &Params) -> Option<Fwd> {
        let [
            ln1,
            q_pre,
            k_pre,
            v_pre,
            attn,
            o_pre,
            x1,
            ln2,
            f1_pre,
            h,
            f3_pre,
            ffn,
            y,
        ] = self.resident(x, p, true)?.try_into().ok()?;
        Some(Fwd {
            ln1,
            q_pre,
            k_pre,
            v_pre,
            attn,
            o_pre,
            x1,
            ln2,
            f1_pre,
            h,
            f3_pre,
            ffn,
            y,
        })
    }
    fn resident(&self, x: &[f32], p: &Params, tape: bool) -> Option<Vec<Vec<f32>>> {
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
        let queue = self.gpu.queue();
        queue.write_buffer(&self.ln1.x, 0, bytemuck::cast_slice(x));
        let mut enc = dev.create_command_encoder(&Default::default());
        let plans: [_; 6] = std::array::from_fn(|i| &self.proj[i].fwd);
        for (i, w) in weights.iter().enumerate() {
            queue.write_buffer(&graph.scales()[i], 0, bytemuck::cast_slice(&w.s));
        }
        self.ln1.load_params(&p.gain1, &p.bias1);
        self.ln2.load_params(&p.gain2, &p.bias2);
        self.encode_graph(
            &mut enc,
            weights.map(|w| {
                let dl = w.lat_dev.as_ref().unwrap();
                (&dl.lat, &dl.s)
            }),
            tape,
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
            graph.full().get_or_init(|| {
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
        let index = queue.submit([enc.finish()]);
        dev.poll(wgpu::PollType::Wait {
            submission_index: Some(index),
            timeout: None,
        })
        .expect("forward poll");
        let view = stage.slice(..end).get_mapped_range().expect("forward map");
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
    pub(super) fn graph_scales(&self) -> &[Buffer] {
        self.graph.get_or_init(|| Graph::new(self)).scales()
    }
    pub(super) fn encode_graph(
        &self,
        enc: &mut CommandEncoder,
        weights: [(&Buffer, &Buffer); 6],
        tape: bool,
    ) {
        let graph = self.graph.get_or_init(|| Graph::new(self));
        let plans: [_; 6] = std::array::from_fn(|i| &self.proj[i].fwd);
        let fresh = self.fresh.get();
        let project = |i: usize, enc: &mut CommandEncoder| {
            let w = weights[i];
            if fresh & (1 << i) == 0 {
                self.proj[i].qb.encode(enc, w.0, w.1);
            }
            plans[i].encode_run(enc);
        };
        let fused = self
            .fused
            .get_or_init(|| super::fused::FusedPlan::new(self));
        fused.encode_ln1(enc, tape);
        for dest in &plans[1..3] {
            let src = plans[0].b_buffer();
            enc.copy_buffer_to_buffer(src, 0, dest.b_buffer(), 0, src.size());
        }
        for i in 0..3 {
            project(i, enc);
        }
        graph.run_qkv(enc);
        fused.encode_attn(enc, &self.attn);
        graph.run(enc, 0, tape);
        project(3, enc);
        graph.run(enc, 1, tape);
        fused.encode_ln2(enc, tape);
        project(4, enc);
        graph.run(enc, 2, tape);
        project(5, enc);
        graph.run(enc, 3, tape);
        self.fresh.set(0b111111);
    }
}
