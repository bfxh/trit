//! 推导/tape 输出分槽拆包（从 io.rs 拆出，给原生快路径腾出行数预算）。

pub(super) fn unpack(tensors: &[&wgpu::Buffer], mut data: &[f32]) -> Vec<Vec<f32>> {
    tensors
        .iter()
        .map(|buf| {
            let (v, rest) = data.split_at((buf.size() / 4) as usize);
            data = rest;
            v.to_vec()
        })
        .collect()
}
