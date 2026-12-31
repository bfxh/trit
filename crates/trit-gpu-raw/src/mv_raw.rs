use super::b4::{B4Plan, CountsPlan};
use super::chain::ChainPlan;
use crate::platform::vk::*;
use ash::vk;
use std::sync::atomic::{Ordering, fence as atomic_fence};

pub(super) fn copy(
    dev: &ash::Device,
    cmd: vk::CommandBuffer,
    src: vk::Buffer,
    dst: vk::Buffer,
    bytes: u64,
) {
    let region = [vk::BufferCopy::default().size(bytes)];
    // SAFETY: 两个缓冲都由当前规划持有且存活到命令缓冲销毁之后。
    unsafe { dev.cmd_copy_buffer(cmd, src, dst, &region) };
}

pub(super) fn make_desc_pool(
    dev: &ash::Device,
    max_sets: u32,
    uniform_count: u32,
    storage_count: u32,
) -> Option<DescPool> {
    let pool = unsafe {
        dev.create_descriptor_pool(
            &vk::DescriptorPoolCreateInfo::default()
                .max_sets(max_sets)
                .pool_sizes(&[
                    vk::DescriptorPoolSize {
                        ty: vk::DescriptorType::UNIFORM_BUFFER,
                        descriptor_count: uniform_count,
                    },
                    vk::DescriptorPoolSize {
                        ty: vk::DescriptorType::STORAGE_BUFFER,
                        descriptor_count: storage_count,
                    },
                ]),
            None,
        )
    }
    .ok()?;
    Some(DescPool {
        dev: dev.clone(),
        pool,
    })
}

pub(super) fn make_cmd_pool(dev: &ash::Device, family: u32) -> Option<CmdPool> {
    let pool = unsafe {
        dev.create_command_pool(
            &vk::CommandPoolCreateInfo::default().queue_family_index(family),
            None,
        )
    }
    .ok()?;
    Some(CmdPool {
        dev: dev.clone(),
        pool,
    })
}

pub(super) fn make_fence(dev: &ash::Device) -> Option<Fence> {
    let f = unsafe {
        dev.create_fence(
            &vk::FenceCreateInfo::default().flags(vk::FenceCreateFlags::SIGNALED),
            None,
        )
    }
    .ok()?;
    Some(Fence {
        dev: dev.clone(),
        f,
    })
}

pub(super) fn alloc_cmd(dev: &ash::Device, pool: vk::CommandPool) -> Option<vk::CommandBuffer> {
    unsafe {
        dev.allocate_command_buffers(
            &vk::CommandBufferAllocateInfo::default()
                .command_pool(pool)
                .level(vk::CommandBufferLevel::PRIMARY)
                .command_buffer_count(1),
        )
    }
    .ok()?
    .into_iter()
    .next()
}

/// 等待上一轮提交完成（轮询 fence，未完成时自旋）。
pub(super) fn wait_submit(dev: &ash::Device, fence: vk::Fence) -> Option<()> {
    // SAFETY: 只观察本规划上一轮提交给同一队列的 fence。
    unsafe {
        loop {
            match dev.wait_for_fences(&[fence], true, 0) {
                Ok(()) => return Some(()),
                Err(vk::Result::TIMEOUT) => std::hint::spin_loop(),
                Err(_) => return None,
            }
        }
    }
}

/// 提交已录制的命令缓冲并等待完成标记；标记超时则回退阻塞等待 fence。
pub(super) fn submit_marker(
    dev: &ash::Device,
    queue: vk::Queue,
    fence: vk::Fence,
    cmd: vk::CommandBuffer,
    marker: &Buf,
) -> Option<()> {
    // SAFETY: 上一轮 fence 已确认完成（调用方先 wait_submit）；同一线程顺序提交。
    let cmds = [cmd];
    let submit = [vk::SubmitInfo::default().command_buffers(&cmds)];
    unsafe {
        std::ptr::write_volatile(marker.mapped as *mut u32, 0);
    }
    atomic_fence(Ordering::Release);
    unsafe {
        dev.reset_fences(&[fence]).ok()?;
        dev.queue_submit(queue, &submit, fence).ok()?;
    }
    let mut seen = false;
    let mut spins = 0u32;
    while spins < 2_000_000 {
        // SAFETY: marker 是 host-visible 映射，写入方是刚提交的命令缓冲。
        if unsafe { std::ptr::read_volatile(marker.mapped as *const u32) } == 1 {
            seen = true;
            break;
        }
        spins += 1;
        std::hint::spin_loop();
    }
    atomic_fence(Ordering::Acquire);
    if !seen {
        // SAFETY: 极端调度停顿下阻塞等待同一次提交的 fence。
        unsafe { dev.wait_for_fences(&[fence], true, u64::MAX).ok()? };
    }
    Some(())
}

pub(super) fn read_words(buf: &Buf, len: usize) -> Vec<u32> {
    // SAFETY: 调用前已完成提交并看到标记；host-visible coherent 映射有效。
    unsafe { std::slice::from_raw_parts(buf.mapped as *const u32, len) }.to_vec()
}

/// 常驻多值执行器：持有三类内核的可增长规划。
pub struct RawMultiValue {
    dev: ash::Device,
    queue: vk::Queue,
    family: u32,
    props: vk::PhysicalDeviceMemoryProperties,
    b4: Option<B4Plan>,
    counts: Option<CountsPlan>,
    chain: Option<ChainPlan>,
}

impl RawMultiValue {
    /// 从已打开的 wgpu 设备取得 Vulkan 原生命令队列与内存属性；非 Vulkan 返回 `None`。
    pub fn new(instance: &wgpu::Instance, device: &wgpu::Device) -> Option<Self> {
        // SAFETY: wgpu 设备/实例由调用方持有；只在本执行器生命周期内复用 raw 句柄。
        let dev_guard = unsafe { device.as_hal::<wgpu::hal::api::Vulkan>() }?;
        let inst_guard = unsafe { instance.as_hal::<wgpu::hal::api::Vulkan>() }?;
        let dev = dev_guard.raw_device().clone();
        let phys = dev_guard.raw_physical_device();
        let raw_queue = dev_guard.raw_queue();
        let raw_inst = inst_guard.shared_instance().raw_instance();
        let props = unsafe { raw_inst.get_physical_device_memory_properties(phys) };
        let fams = unsafe { raw_inst.get_physical_device_queue_family_properties(phys) };
        let mut family = None;
        'search: for (fi, f) in fams.iter().enumerate() {
            for qi in 0..f.queue_count {
                let q = unsafe { dev.get_device_queue(fi as u32, qi) };
                if q == raw_queue {
                    family = Some(fi as u32);
                    break 'search;
                }
            }
        }
        Some(Self {
            dev,
            queue: raw_queue,
            family: family?,
            props,
            b4: None,
            counts: None,
            chain: None,
        })
    }

    fn next_cap(need: u32) -> u32 {
        need.max(64).next_power_of_two()
    }

    fn ensure_b4(&mut self, words: u32) -> Option<&mut B4Plan> {
        let ok = self.b4.as_ref().is_some_and(|p| p.cap_words >= words);
        if !ok {
            let cap = Self::next_cap(words);
            let plan = B4Plan::new(&self.dev, self.queue, self.family, &self.props, cap)?;
            self.b4 = Some(plan);
        }
        self.b4.as_mut()
    }

    fn ensure_counts(&mut self, words: u32) -> Option<&mut CountsPlan> {
        let ok = self.counts.as_ref().is_some_and(|p| p.cap_words >= words);
        if !ok {
            let cap = Self::next_cap(words);
            let plan = CountsPlan::new(&self.dev, self.queue, self.family, &self.props, cap)?;
            self.counts = Some(plan);
        }
        self.counts.as_mut()
    }

    fn ensure_chain(&mut self, count: u32) -> Option<&mut ChainPlan> {
        let ok = self.chain.as_ref().is_some_and(|p| p.cap_elems >= count);
        if !ok {
            let cap = Self::next_cap(count);
            let plan = ChainPlan::new(&self.dev, self.queue, self.family, &self.props, cap)?;
            self.chain = Some(plan);
        }
        self.chain.as_mut()
    }
    /// `(b4_ops 容量字数, b4_counts 容量字数, chain 容量元素数)`；0 表示尚未建立该规划。
    pub fn capacities(&self) -> (u32, u32, u32) {
        (
            self.b4.as_ref().map_or(0, |p| p.cap_words),
            self.counts.as_ref().map_or(0, |p| p.cap_words),
            self.chain.as_ref().map_or(0, |p| p.cap_elems),
        )
    }

    /// 提交一次常驻 `b4_ops`；输入是已打包的双轨字（长度必须等于 `words`）。
    #[allow(clippy::too_many_arguments)]
    pub fn b4_apply(
        &mut self,
        words: u32,
        op: u32,
        mode: u32,
        a_t: &[u32],
        a_f: &[u32],
        b_t: &[u32],
        b_f: &[u32],
    ) -> Option<(Vec<u32>, Vec<u32>)> {
        let plan = self.ensure_b4(words)?;
        plan.run(words, op, mode, a_t, a_f, b_t, b_f)
    }

    /// 提交一次常驻 `b4_counts`；返回 `[N, F, T, B]`。
    pub fn b4_counts(
        &mut self,
        words: u32,
        last_mask: u32,
        t: &[u32],
        f: &[u32],
    ) -> Option<[u32; 4]> {
        let plan = self.ensure_counts(words)?;
        plan.run(words, last_mask, t, f)
    }

    /// 提交一次常驻 `chain_ops`；输入是长度 `count` 的链值数组。
    pub fn chain_apply(
        &mut self,
        levels: u32,
        op: u32,
        kind: u32,
        count: u32,
        a: &[u32],
        b: &[u32],
    ) -> Option<Vec<u32>> {
        let plan = self.ensure_chain(count)?;
        plan.run(levels, op, kind, count, a, b)
    }
}
