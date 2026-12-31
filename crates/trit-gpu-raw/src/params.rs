//! 量化 scale / LN 参数缓存：变化时经 wgpu 队列写回并等待对设备可见，未变则零提交。

pub(crate) fn sync(
    cache: &mut [Vec<f32>],
    scale_bufs: &[wgpu::Buffer; 6],
    ln_bufs: &[wgpu::Buffer; 4],
    queue: &wgpu::Queue,
    device: &wgpu::Device,
    scales: [&[f32]; 6],
    lns: [&[f32]; 4],
) {
    let mut changed = false;
    for i in 0..6 {
        if cache[i].as_slice() != scales[i] {
            queue.write_buffer(&scale_bufs[i], 0, bytemuck::cast_slice(scales[i]));
            cache[i].clear();
            cache[i].extend_from_slice(scales[i]);
            changed = true;
        }
    }
    for j in 0..4 {
        let slot = 6 + j;
        if cache[slot].as_slice() != lns[j] {
            queue.write_buffer(&ln_bufs[j], 0, bytemuck::cast_slice(lns[j]));
            cache[slot].clear();
            cache[slot].extend_from_slice(lns[j]);
            changed = true;
        }
    }
    if changed {
        let enc = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        let sub = queue.submit([enc.finish()]);
        let _ = device.poll(wgpu::PollType::Wait {
            submission_index: Some(sub),
            timeout: None,
        });
    }
}
