use super::raw::*;
use crate::platform::vk::*;
use ash::vk;

const CHAIN_L: &[(u32, bool)] = &[(0, false), (1, false), (2, false), (3, true)];

/// 有限 MV 链内核的常驻规划。
pub(super) struct ChainPlan {
    _pipe: Pipe,
    _desc: DescPool,
    _cmd_pool: CmdPool,
    _fence: Fence,
    cmd: vk::CommandBuffer,
    fence: vk::Fence,
    queue: vk::Queue,
    dev: ash::Device,
    pub(super) cap_elems: u32,
    staging_a: Buf,
    staging_b: Buf,
    staging_out: Buf,
    _dev_a: Buf,
    _dev_b: Buf,
    _dev_out: Buf,
    params: Buf,
    marker: Buf,
}

impl ChainPlan {
    pub(super) fn new(
        dev: &ash::Device,
        queue: vk::Queue,
        family: u32,
        props: &vk::PhysicalDeviceMemoryProperties,
        cap_elems: u32,
    ) -> Option<Self> {
        let bytes = u64::from(cap_elems) * 4;
        let host_in = vk::BufferUsageFlags::TRANSFER_SRC;
        let host_out = vk::BufferUsageFlags::TRANSFER_DST;
        let dev_in = vk::BufferUsageFlags::STORAGE_BUFFER | vk::BufferUsageFlags::TRANSFER_DST;
        let dev_out = vk::BufferUsageFlags::STORAGE_BUFFER | vk::BufferUsageFlags::TRANSFER_SRC;
        let staging_a = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_b = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_out = Buf::new(dev, props, bytes, host_out, true)?;
        let dev_a = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_b = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_out = Buf::new(dev, props, bytes, dev_out, false)?;
        let params = Buf::new(
            dev,
            props,
            UNIFORM_STRIDE,
            vk::BufferUsageFlags::UNIFORM_BUFFER,
            true,
        )?;
        params.zero();
        let marker = Buf::new(dev, props, 4, host_out, true)?;
        marker.zero();
        let desc = make_desc_pool(dev, 1, 1, 3)?;
        let binds = vec![
            Bind {
                buf: dev_a.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_b.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_out.handle(),
                range: bytes,
            },
            Bind {
                buf: params.handle(),
                range: UNIFORM_STRIDE,
            },
        ];
        let pipe = Pipe::new(
            dev,
            desc.pool,
            include_str!("../../trit-gpu/src/mv_chain.wgsl"),
            "chain_ops",
            CHAIN_L,
            &[binds],
        )?;
        let cmd_pool = make_cmd_pool(dev, family)?;
        let fence_holder = make_fence(dev)?;
        let fence = fence_holder.f;
        let cmd = alloc_cmd(dev, cmd_pool.pool)?;
        // SAFETY: 同 B4Plan；有限链内核每元素一 u32，屏障顺序一致。
        unsafe {
            dev.begin_command_buffer(cmd, &vk::CommandBufferBeginInfo::default())
                .ok()?;
            copy(dev, cmd, staging_a.handle(), dev_a.handle(), bytes);
            copy(dev, cmd, staging_b.handle(), dev_b.handle(), bytes);
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_WRITE,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_READ,
            );
            dispatch(dev, cmd, &pipe, 0, (cap_elems.div_ceil(64), 1, 1));
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_WRITE,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_READ,
            );
            copy(dev, cmd, dev_out.handle(), staging_out.handle(), bytes);
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_WRITE,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_WRITE,
            );
            dev.cmd_fill_buffer(cmd, marker.handle(), 0, 4, 1);
            dev.end_command_buffer(cmd).ok()?;
        }
        Some(Self {
            _pipe: pipe,
            _desc: desc,
            _cmd_pool: cmd_pool,
            _fence: fence_holder,
            cmd,
            fence,
            queue,
            dev: dev.clone(),
            cap_elems,
            staging_a,
            staging_b,
            staging_out,
            _dev_a: dev_a,
            _dev_b: dev_b,
            _dev_out: dev_out,
            params,
            marker,
        })
    }

    pub(super) fn run(
        &mut self,
        levels: u32,
        op: u32,
        kind: u32,
        count: u32,
        a: &[u32],
        b: &[u32],
    ) -> Option<Vec<u32>> {
        let n = count as usize;
        if count == 0 || count > self.cap_elems || a.len() != n || b.len() != n {
            return None;
        }
        wait_submit(&self.dev, self.fence)?;
        self.staging_a.write_bytes(bytemuck::cast_slice(a));
        self.staging_b.write_bytes(bytemuck::cast_slice(b));
        self.params
            .write_bytes(bytemuck::cast_slice(&[levels, op, kind, count]));
        submit_marker(&self.dev, self.queue, self.fence, self.cmd, &self.marker)?;
        Some(read_words(&self.staging_out, n))
    }
}

impl Drop for ChainPlan {
    fn drop(&mut self) {
        // SAFETY: 销毁命令缓冲/资源前等最后一次提交完成。
        unsafe {
            let _ = self.dev.wait_for_fences(&[self.fence], true, u64::MAX);
        }
    }
}
