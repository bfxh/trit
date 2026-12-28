//! 输出分块同步：GPU 每拷完一块同时写 event 与 marker，host 校验后立即消费。

use super::RawInfer;
use ash::vk;

/// 持有每块输出完成事件；析构时由 Vulkan 设备销毁，避免早期构造失败泄漏。
pub(super) struct OutEvs {
    dev: ash::Device,
    ev: Vec<vk::Event>,
}

impl OutEvs {
    pub(super) fn new(dev: &ash::Device, n: usize) -> Option<Self> {
        let mut ev = Vec::with_capacity(n);
        for _ in 0..n {
            match unsafe { dev.create_event(&vk::EventCreateInfo::default(), None) } {
                Ok(e) => ev.push(e),
                Err(_) => {
                    for e in ev {
                        unsafe { dev.destroy_event(e, None) };
                    }
                    return None;
                }
            }
        }
        Some(Self {
            dev: dev.clone(),
            ev,
        })
    }

    pub(super) fn raw(&self, i: usize) -> vk::Event {
        self.ev[i]
    }

    pub(super) fn reset(&self) -> Option<()> {
        for &e in &self.ev {
            unsafe { self.dev.reset_event(e).ok()? };
        }
        Some(())
    }

    pub(super) fn wait(&self, i: usize, fence: vk::Fence) -> Option<()> {
        let mut spins = 0u32;
        loop {
            if let Ok(true) = unsafe { self.dev.get_event_status(self.ev[i]) } {
                return Some(());
            }
            if spins >= 2_000_000 {
                unsafe { self.dev.wait_for_fences(&[fence], true, u64::MAX).ok()? };
                return Some(());
            }
            spins += 1;
            std::hint::spin_loop();
        }
    }
}

impl Drop for OutEvs {
    fn drop(&mut self) {
        for &e in &self.ev {
            unsafe { self.dev.destroy_event(e, None) };
        }
    }
}

impl RawInfer {
    /// 逐块等待 marker 与 event，确认该块已落 host 映射后立即拷贝进目标缓冲。
    pub(super) fn drain_out(
        &self,
        into: Option<&mut Vec<f32>>,
        mut fresh: Option<Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        let mut into = into;
        if let Some(d) = into.as_deref_mut() {
            d.clear();
        }
        let ch = self.out_len / 4;
        let mbase = self.marker.mapped as *const u32;
        let obase = self.staging_out.mapped as *const f32;
        for c in 0..4usize {
            let mut spins = 0u32;
            while unsafe { std::ptr::read_volatile(mbase.add(c)) } != 1 {
                if spins >= 2_000_000 {
                    unsafe {
                        self.dev
                            .wait_for_fences(&[self.fence], true, u64::MAX)
                            .ok()?
                    };
                    break;
                }
                spins += 1;
                std::hint::spin_loop();
            }
            self.events.wait(c, self.fence)?;
            let n = if c == 3 { self.out_len - 3 * ch } else { ch };
            // SAFETY: 块 marker 与 event 均已确认，该块在 host 映射中完整落盘。
            let src = unsafe { std::slice::from_raw_parts(obase.add(c * ch), n) };
            match into.as_deref_mut() {
                Some(dst) => dst.extend_from_slice(src),
                None => fresh = Some(self.finish_fresh(fresh?, src)),
            }
        }
        std::sync::atomic::fence(std::sync::atomic::Ordering::Acquire);
        Some(if into.is_some() {
            Vec::new()
        } else {
            vec![fresh?]
        })
    }
}
