//! One bind-group layout and one descriptor set shared by both entries, plus a
//! compute pipeline per entry. Both shaders declare the same six bindings —
//! `ap`/`an`/`bp`/`bn` as read-only storage, `dst` as read-write storage and the
//! 12-byte `Params` uniform — so one set feeds both pipelines and neither entry
//! can see a different input buffer than the other.

use std::ffi::CStr;

use ash::vk;

use crate::vk::{Buf, Ctx};

pub const BINDINGS: u32 = 6;
pub const BATCH: usize = 20;

/// Every handle here is kept for its lifetime and never read: the process is a
/// one-shot benchmark that exits without teardown, and destroying these in the
/// wrong order is a Vulkan error, so leaking is the deliberate choice.
#[allow(dead_code)]
pub struct Session {
    pub set_layout: vk::DescriptorSetLayout,
    pub layout: vk::PipelineLayout,
    pub pool: vk::DescriptorPool,
    pub set: vk::DescriptorSet,
    pub cmd_pool: vk::CommandPool,
    pub cmds: Vec<vk::CommandBuffer>,
    pub fence: vk::Fence,
}

#[allow(dead_code)]
pub struct Entry {
    pub name: &'static str,
    pub pipeline: vk::Pipeline,
    pub module: vk::ShaderModule,
    pub grid: (u32, u32, u32),
    pub shared_bytes: u32,
}

pub struct Buffers {
    pub ap: Buf,
    pub an: Buf,
    pub bp: Buf,
    pub bn: Buf,
    pub dst: Buf,
    pub params: Buf,
}

impl Session {
    pub fn new(ctx: &Ctx, bufs: &Buffers) -> Result<Self, String> {
        let mut bindings = Vec::with_capacity(BINDINGS as usize);
        for i in 0..BINDINGS {
            let ty = if i == 5 {
                vk::DescriptorType::UNIFORM_BUFFER
            } else {
                vk::DescriptorType::STORAGE_BUFFER
            };
            bindings.push(
                vk::DescriptorSetLayoutBinding::default()
                    .binding(i)
                    .descriptor_type(ty)
                    .descriptor_count(1)
                    .stage_flags(vk::ShaderStageFlags::COMPUTE),
            );
        }
        let dslci = vk::DescriptorSetLayoutCreateInfo::default().bindings(&bindings);
        let set_layout = unsafe { ctx.device.create_descriptor_set_layout(&dslci, None) }
            .map_err(|e| format!("create_descriptor_set_layout: {e:?}"))?;

        let layouts = [set_layout];
        let plci = vk::PipelineLayoutCreateInfo::default().set_layouts(&layouts);
        let layout = unsafe { ctx.device.create_pipeline_layout(&plci, None) }
            .map_err(|e| format!("create_pipeline_layout: {e:?}"))?;

        let pool_sizes = [
            vk::DescriptorPoolSize::default()
                .ty(vk::DescriptorType::STORAGE_BUFFER)
                .descriptor_count(5),
            vk::DescriptorPoolSize::default()
                .ty(vk::DescriptorType::UNIFORM_BUFFER)
                .descriptor_count(1),
        ];
        let dpci = vk::DescriptorPoolCreateInfo::default()
            .max_sets(1)
            .pool_sizes(&pool_sizes);
        let pool = unsafe { ctx.device.create_descriptor_pool(&dpci, None) }
            .map_err(|e| format!("create_descriptor_pool: {e:?}"))?;
        let asl = [set_layout];
        let dsai = vk::DescriptorSetAllocateInfo::default()
            .descriptor_pool(pool)
            .set_layouts(&asl);
        let set = unsafe { ctx.device.allocate_descriptor_sets(&dsai) }
            .map_err(|e| format!("allocate_descriptor_sets: {e:?}"))?
            .remove(0);

        let infos: Vec<vk::DescriptorBufferInfo> = [
            &bufs.ap,
            &bufs.an,
            &bufs.bp,
            &bufs.bn,
            &bufs.dst,
            &bufs.params,
        ]
        .iter()
        .map(|b| {
            vk::DescriptorBufferInfo::default()
                .buffer(b.buffer)
                .offset(0)
                .range(b.size)
        })
        .collect();
        let writes: Vec<vk::WriteDescriptorSet> = (0..BINDINGS)
            .map(|i| {
                vk::WriteDescriptorSet::default()
                    .dst_set(set)
                    .dst_binding(i)
                    .descriptor_type(if i == 5 {
                        vk::DescriptorType::UNIFORM_BUFFER
                    } else {
                        vk::DescriptorType::STORAGE_BUFFER
                    })
                    .buffer_info(std::slice::from_ref(&infos[i as usize]))
            })
            .collect();
        unsafe { ctx.device.update_descriptor_sets(&writes, &[]) };

        let cpci = vk::CommandPoolCreateInfo::default()
            .queue_family_index(ctx.qf)
            .flags(vk::CommandPoolCreateFlags::RESET_COMMAND_BUFFER);
        let cmd_pool = unsafe { ctx.device.create_command_pool(&cpci, None) }
            .map_err(|e| format!("create_command_pool: {e:?}"))?;
        let cbai = vk::CommandBufferAllocateInfo::default()
            .command_pool(cmd_pool)
            .level(vk::CommandBufferLevel::PRIMARY)
            .command_buffer_count(BATCH as u32);
        let cmds = unsafe { ctx.device.allocate_command_buffers(&cbai) }
            .map_err(|e| format!("allocate_command_buffers: {e:?}"))?;
        let fence = unsafe {
            ctx.device
                .create_fence(&vk::FenceCreateInfo::default(), None)
        }
        .map_err(|e| format!("create_fence: {e:?}"))?;

        Ok(Session {
            set_layout,
            layout,
            pool,
            set,
            cmd_pool,
            cmds,
            fence,
        })
    }

    pub fn make_entry(
        &self,
        ctx: &Ctx,
        name: &'static str,
        entry_point: &CStr,
        words: &[u32],
        grid: (u32, u32, u32),
        shared_bytes: u32,
    ) -> Result<Entry, String> {
        let smci = vk::ShaderModuleCreateInfo::default().code(words);
        let module = unsafe { ctx.device.create_shader_module(&smci, None) }
            .map_err(|e| format!("create_shader_module({name}): {e:?}"))?;
        let stage = vk::PipelineShaderStageCreateInfo::default()
            .stage(vk::ShaderStageFlags::COMPUTE)
            .module(module)
            .name(entry_point);
        let cpci = vk::ComputePipelineCreateInfo::default()
            .stage(stage)
            .layout(self.layout);
        let pipeline = unsafe {
            ctx.device
                .create_compute_pipelines(vk::PipelineCache::null(), &[cpci], None)
        }
        .map_err(|(e, _)| format!("create_compute_pipelines({name}): {e:?}"))?
        .remove(0);
        Ok(Entry {
            name,
            pipeline,
            module,
            grid,
            shared_bytes,
        })
    }

    /// Records one dispatch into `cmd` and submits it. Mirrors the repo's
    /// `submit_compute`: a fresh encoder per submit, one dispatch, no clear
    /// (neither entry uses split-K, so `grid.2` is always 1).
    fn record_and_submit(
        &self,
        ctx: &Ctx,
        cmd: vk::CommandBuffer,
        e: &Entry,
    ) -> Result<(), String> {
        unsafe {
            ctx.device
                .reset_command_buffer(cmd, vk::CommandBufferResetFlags::empty())
                .map_err(|e| format!("reset_command_buffer: {e:?}"))?;
            let begin = vk::CommandBufferBeginInfo::default()
                .flags(vk::CommandBufferUsageFlags::ONE_TIME_SUBMIT);
            ctx.device
                .begin_command_buffer(cmd, &begin)
                .map_err(|e| format!("begin_command_buffer: {e:?}"))?;
            ctx.device
                .cmd_bind_pipeline(cmd, vk::PipelineBindPoint::COMPUTE, e.pipeline);
            ctx.device.cmd_bind_descriptor_sets(
                cmd,
                vk::PipelineBindPoint::COMPUTE,
                self.layout,
                0,
                &[self.set],
                &[],
            );
            ctx.device.cmd_dispatch(cmd, e.grid.0, e.grid.1, e.grid.2);
            ctx.device
                .end_command_buffer(cmd)
                .map_err(|e| format!("end_command_buffer: {e:?}"))?;
            let cbs = [cmd];
            let si = vk::SubmitInfo::default().command_buffers(&cbs);
            ctx.device
                .queue_submit(ctx.queue, &[si], vk::Fence::null())
                .map_err(|e| format!("queue_submit: {e:?}"))?;
        }
        Ok(())
    }

    /// Blocks until everything already submitted to the queue has retired.
    ///
    /// The queue is FIFO, so an empty submit carrying an unsignalled fence
    /// completes after every earlier submit. `vkQueueWaitIdle` would also work
    /// but costs a full device idle, which is milliseconds on this driver and
    /// would swamp a 20-86 us kernel.
    fn drain(&self, ctx: &Ctx, name: &str) -> Result<(), String> {
        unsafe {
            let si = vk::SubmitInfo::default();
            ctx.device
                .queue_submit(ctx.queue, &[si], self.fence)
                .map_err(|e| format!("drain submit: {e:?}"))?;
            ctx.device
                .wait_for_fences(&[self.fence], true, u64::MAX)
                .map_err(|err| {
                    let detail = ctx.fault_report();
                    format!("wait_for_fences({name}): {err:?} {detail}")
                })?;
            ctx.device
                .reset_fences(&[self.fence])
                .map_err(|e| format!("reset_fences: {e:?}"))?;
        }
        Ok(())
    }

    /// BATCH separate submits, then one blocking wait — the repo's
    /// `batch_ns_per` shape. Returns nanoseconds per submit.
    pub fn batch_ns(&self, ctx: &Ctx, e: &Entry) -> Result<f64, String> {
        let t0 = std::time::Instant::now();
        for cmd in &self.cmds {
            self.record_and_submit(ctx, *cmd, e)?;
        }
        self.drain(ctx, e.name)?;
        Ok(t0.elapsed().as_nanos() as f64 / BATCH as f64)
    }

    /// One submit, then wait — used by warmups and by exactness checks.
    pub fn run_once(&self, ctx: &Ctx, e: &Entry) -> Result<(), String> {
        self.record_and_submit(ctx, self.cmds[0], e)?;
        self.drain(ctx, e.name)
    }
}
