use super::AttnCore;

impl AttnCore<'_> {
    pub(super) fn read(&self, buf: &wgpu::Buffer, len: usize) -> Vec<f32> {
        // 推理不分配回读区；只有调试读取完整概率矩阵时才扩至 O(T²)。
        let bytes = (len * 4) as u64;
        assert!(bytes <= buf.size());
        let mut pool = self.stage.lock().unwrap_or_else(|err| {
            // An interrupted read can leave a mapping pending or active.
            let mut slot = err.into_inner();
            *slot = None;
            self.stage.clear_poison();
            slot
        });
        if pool.as_ref().is_none_or(|buf| buf.size() < bytes) {
            *pool = Some(self.device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("attn-stage"),
                size: bytes,
                usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            }));
        }
        let stage = pool.as_ref().unwrap();
        let mut enc = self.device.create_command_encoder(&Default::default());
        enc.copy_buffer_to_buffer(buf, 0, stage, 0, bytes);
        enc.map_buffer_on_submit(stage, wgpu::MapMode::Read, ..bytes, |_| {});
        let index = self.queue.submit([enc.finish()]);
        self.device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(index),
                timeout: None,
            })
            .expect("attention poll");
        let data = stage.slice(..bytes).get_mapped_range().expect("map attn");
        let out = bytemuck::cast_slice(&data).to_vec();
        drop(data);
        stage.unmap();
        out
    }
}
