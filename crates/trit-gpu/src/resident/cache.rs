//! 常驻前向参数上传缓存：权重行 scale 与两层 LN 的 gain/bias 仅在变化时上传。

use super::Graph;
use crate::block::{Block, Params, ProjW};
use wgpu::Queue;

impl Graph {
    pub(in crate::block::resident) fn sync(
        &self,
        queue: &Queue,
        b: &Block<'_>,
        weights: [&ProjW; 6],
        p: &Params,
        x: &[f32],
    ) {
        queue.write_buffer(&b.ln1.x, 0, bytemuck::cast_slice(x));
        let mut cache = self.cached.borrow_mut();
        for (i, w) in weights.iter().enumerate() {
            if cache[i].as_slice() != w.s.as_slice() {
                queue.write_buffer(&self.scales[i], 0, bytemuck::cast_slice(&w.s));
                cache[i].clone_from(&w.s);
            }
        }
        let lns: [(&wgpu::Buffer, &[f32]); 4] = [
            (&b.ln1.gain, &p.gain1),
            (&b.ln1.bias, &p.bias1),
            (&b.ln2.gain, &p.gain2),
            (&b.ln2.bias, &p.bias2),
        ];
        for (i, (buf, vals)) in lns.into_iter().enumerate() {
            let slot = &mut cache[6 + i];
            if slot.as_slice() != vals {
                queue.write_buffer(buf, 0, bytemuck::cast_slice(vals));
                *slot = vals.to_vec();
            }
        }
    }

    pub(in crate::block::resident) fn invalidate(&self) {
        for slot in self.cached.borrow_mut().iter_mut() {
            slot.clear();
        }
    }
}
