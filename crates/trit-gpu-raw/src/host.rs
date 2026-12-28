//! 原生快路径的 host 侧参数同步与新输出缓冲预热。

use super::RawInfer;

impl RawInfer {
    pub(super) fn sync_params(
        &mut self,
        queue: &wgpu::Queue,
        device: &wgpu::Device,
        scales: [&[f32]; 6],
        lns: [&[f32]; 4],
    ) {
        let mut changed = false;
        for i in 0..6 {
            if self.cache[i].as_slice() != scales[i] {
                queue.write_buffer(&self.scale_bufs[i], 0, bytemuck::cast_slice(scales[i]));
                self.cache[i].clear();
                self.cache[i].extend_from_slice(scales[i]);
                changed = true;
            }
        }
        for j in 0..4 {
            let slot = 6 + j;
            if self.cache[slot].as_slice() != lns[j] {
                queue.write_buffer(&self.ln_bufs[j], 0, bytemuck::cast_slice(lns[j]));
                self.cache[slot].clear();
                self.cache[slot].extend_from_slice(lns[j]);
                changed = true;
            }
        }
        if changed {
            let enc =
                device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
            let sub = queue.submit([enc.finish()]);
            let _ = device.poll(wgpu::PollType::Wait {
                submission_index: Some(sub),
                timeout: None,
            });
        }
    }

    /// 在 GPU 执行当前提交的同时分配并触碰新输出 Vec 的页，避免返回前集中缺页。
    pub(super) fn warm_fresh(&self) -> Vec<f32> {
        let mut v: Vec<f32> = Vec::with_capacity(self.out_len);
        let p = v.as_mut_ptr();
        let mut i = 0usize;
        // SAFETY: 指针指向 out_len 容量；只写已分配范围内的元素，不读取。
        unsafe {
            while i < self.out_len {
                std::ptr::write_volatile(p.add(i), 0.0);
                i += 1024;
            }
            if self.out_len > 0 {
                std::ptr::write_volatile(p.add(self.out_len - 1), 0.0);
            }
        }
        v
    }

    /// 将已完成映射的输出写入预热过的新 Vec（容量已够，不再触发扩容）。
    pub(super) fn finish_fresh(&self, mut v: Vec<f32>, out: &[f32]) -> Vec<f32> {
        v.extend_from_slice(out);
        v
    }
}
