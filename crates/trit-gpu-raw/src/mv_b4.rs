use super::raw::*;
use crate::platform::vk::*;
use ash::vk;

const B4_OPS_L: &[(u32, bool)] = &[
    (0, false),
    (1, false),
    (2, false),
    (3, false),
    (4, false),
    (5, false),
    (6, true),
];
const COUNTS_L: &[(u32, bool)] = &[(0, false), (1, false), (2, false), (3, true)];

/// Belnap FOUR 双轨位切片的常驻规划。
pub(super) struct B4Plan {
    _pipe: Pipe,
    _desc: DescPool,
    _cmd_pool: CmdPool,
    _fence: Fence,
    cmd: vk::CommandBuffer,
    fence: vk::Fence,
    queue: vk::Queue,
    dev: ash::Device,
    pub(super) cap_words: u32,
    staging_a_t: Buf,
    staging_a_f: Buf,
    staging_b_t: Buf,
    staging_b_f: Buf,
    staging_out_t: Buf,
    staging_out_f: Buf,
    _dev_a_t: Buf,
    _dev_a_f: Buf,
    _dev_b_t: Buf,
    _dev_b_f: Buf,
    _dev_out_t: Buf,
    _dev_out_f: Buf,
    params: Buf,
    marker: Buf,
}

impl B4Plan {
    pub(super) fn new(
        dev: &ash::Device,
        queue: vk::Queue,
        family: u32,
        props: &vk::PhysicalDeviceMemoryProperties,
        cap_words: u32,
    ) -> Option<Self> {
        let bytes = u64::from(cap_words) * 4;
        let host_in = vk::BufferUsageFlags::TRANSFER_SRC;
        let host_out = vk::BufferUsageFlags::TRANSFER_DST;
        let dev_in = vk::BufferUsageFlags::STORAGE_BUFFER | vk::BufferUsageFlags::TRANSFER_DST;
        let dev_out = vk::BufferUsageFlags::STORAGE_BUFFER | vk::BufferUsageFlags::TRANSFER_SRC;
        let staging_a_t = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_a_f = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_b_t = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_b_f = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_out_t = Buf::new(dev, props, bytes, host_out, true)?;
        let staging_out_f = Buf::new(dev, props, bytes, host_out, true)?;
        let dev_a_t = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_a_f = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_b_t = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_b_f = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_out_t = Buf::new(dev, props, bytes, dev_out, false)?;
        let dev_out_f = Buf::new(dev, props, bytes, dev_out, false)?;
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
        let desc = make_desc_pool(dev, 1, 1, 6)?;
        let binds = vec![
            Bind {
                buf: dev_a_t.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_a_f.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_b_t.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_b_f.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_out_t.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_out_f.handle(),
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
            include_str!("../../trit-gpu/src/b4.wgsl"),
            "b4_ops",
            B4_OPS_L,
            &[binds],
        )?;
        let cmd_pool = make_cmd_pool(dev, family)?;
        let fence_holder = make_fence(dev)?;
        let fence = fence_holder.f;
        let cmd = alloc_cmd(dev, cmd_pool.pool)?;
        // SAFETY: 全部缓冲与管道由本结构独占；命令缓冲只录制一次。
        unsafe {
            dev.begin_command_buffer(cmd, &vk::CommandBufferBeginInfo::default())
                .ok()?;
            copy(dev, cmd, staging_a_t.handle(), dev_a_t.handle(), bytes);
            copy(dev, cmd, staging_a_f.handle(), dev_a_f.handle(), bytes);
            copy(dev, cmd, staging_b_t.handle(), dev_b_t.handle(), bytes);
            copy(dev, cmd, staging_b_f.handle(), dev_b_f.handle(), bytes);
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_WRITE,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_READ,
            );
            dispatch(dev, cmd, &pipe, 0, (cap_words.div_ceil(64), 1, 1));
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_WRITE,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_READ,
            );
            copy(dev, cmd, dev_out_t.handle(), staging_out_t.handle(), bytes);
            copy(dev, cmd, dev_out_f.handle(), staging_out_f.handle(), bytes);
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
            cap_words,
            staging_a_t,
            staging_a_f,
            staging_b_t,
            staging_b_f,
            staging_out_t,
            staging_out_f,
            _dev_a_t: dev_a_t,
            _dev_a_f: dev_a_f,
            _dev_b_t: dev_b_t,
            _dev_b_f: dev_b_f,
            _dev_out_t: dev_out_t,
            _dev_out_f: dev_out_f,
            params,
            marker,
        })
    }
    #[allow(clippy::too_many_arguments)]
    pub(super) fn run(
        &mut self,
        words: u32,
        op: u32,
        mode: u32,
        a_t: &[u32],
        a_f: &[u32],
        b_t: &[u32],
        b_f: &[u32],
    ) -> Option<(Vec<u32>, Vec<u32>)> {
        let n = words as usize;
        if words == 0
            || words > self.cap_words
            || a_t.len() != n
            || a_f.len() != n
            || b_t.len() != n
            || b_f.len() != n
        {
            return None;
        }
        wait_submit(&self.dev, self.fence)?;
        self.staging_a_t.write_bytes(bytemuck::cast_slice(a_t));
        self.staging_a_f.write_bytes(bytemuck::cast_slice(a_f));
        self.staging_b_t.write_bytes(bytemuck::cast_slice(b_t));
        self.staging_b_f.write_bytes(bytemuck::cast_slice(b_f));
        self.params
            .write_bytes(bytemuck::cast_slice(&[words, op, mode, 0]));
        submit_marker(&self.dev, self.queue, self.fence, self.cmd, &self.marker)?;
        Some((
            read_words(&self.staging_out_t, n),
            read_words(&self.staging_out_f, n),
        ))
    }
}

impl Drop for B4Plan {
    fn drop(&mut self) {
        // SAFETY: 销毁命令缓冲/资源前等最后一次提交完成。
        unsafe {
            let _ = self.dev.wait_for_fences(&[self.fence], true, u64::MAX);
        }
    }
}

/// `b4_counts` 的常驻规划。
pub(super) struct CountsPlan {
    _pipe: Pipe,
    _desc: DescPool,
    _cmd_pool: CmdPool,
    _fence: Fence,
    cmd: vk::CommandBuffer,
    fence: vk::Fence,
    queue: vk::Queue,
    dev: ash::Device,
    pub(super) cap_words: u32,
    staging_t: Buf,
    staging_f: Buf,
    staging_out: Buf,
    _dev_t: Buf,
    _dev_f: Buf,
    _dev_counts: Buf,
    params: Buf,
    marker: Buf,
}

impl CountsPlan {
    pub(super) fn new(
        dev: &ash::Device,
        queue: vk::Queue,
        family: u32,
        props: &vk::PhysicalDeviceMemoryProperties,
        cap_words: u32,
    ) -> Option<Self> {
        let bytes = u64::from(cap_words) * 4;
        let host_in = vk::BufferUsageFlags::TRANSFER_SRC;
        let host_out = vk::BufferUsageFlags::TRANSFER_DST;
        let dev_in = vk::BufferUsageFlags::STORAGE_BUFFER | vk::BufferUsageFlags::TRANSFER_DST;
        let dev_counts = vk::BufferUsageFlags::STORAGE_BUFFER
            | vk::BufferUsageFlags::TRANSFER_DST
            | vk::BufferUsageFlags::TRANSFER_SRC;
        let staging_t = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_f = Buf::new(dev, props, bytes, host_in, true)?;
        let staging_out = Buf::new(dev, props, 16, host_out, true)?;
        let dev_t = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_f = Buf::new(dev, props, bytes, dev_in, false)?;
        let dev_counts = Buf::new(dev, props, 16, dev_counts, false)?;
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
                buf: dev_t.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_f.handle(),
                range: bytes,
            },
            Bind {
                buf: dev_counts.handle(),
                range: 16,
            },
            Bind {
                buf: params.handle(),
                range: UNIFORM_STRIDE,
            },
        ];
        let pipe = Pipe::new(
            dev,
            desc.pool,
            include_str!("../../trit-gpu/src/b4.wgsl"),
            "b4_counts",
            COUNTS_L,
            &[binds],
        )?;
        let cmd_pool = make_cmd_pool(dev, family)?;
        let fence_holder = make_fence(dev)?;
        let fence = fence_holder.f;
        let cmd = alloc_cmd(dev, cmd_pool.pool)?;
        // SAFETY: 同 B4Plan；counts 在每次录制内先清零再原子累加。
        unsafe {
            dev.begin_command_buffer(cmd, &vk::CommandBufferBeginInfo::default())
                .ok()?;
            dev.cmd_fill_buffer(cmd, dev_counts.handle(), 0, 16, 0);
            copy(dev, cmd, staging_t.handle(), dev_t.handle(), bytes);
            copy(dev, cmd, staging_f.handle(), dev_f.handle(), bytes);
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_WRITE,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_READ | vk::AccessFlags::SHADER_WRITE,
            );
            dispatch(dev, cmd, &pipe, 0, (cap_words.div_ceil(64), 1, 1));
            barrier(
                dev,
                cmd,
                vk::PipelineStageFlags::COMPUTE_SHADER,
                vk::AccessFlags::SHADER_WRITE,
                vk::PipelineStageFlags::TRANSFER,
                vk::AccessFlags::TRANSFER_READ,
            );
            copy(dev, cmd, dev_counts.handle(), staging_out.handle(), 16);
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
            cap_words,
            staging_t,
            staging_f,
            staging_out,
            _dev_t: dev_t,
            _dev_f: dev_f,
            _dev_counts: dev_counts,
            params,
            marker,
        })
    }

    pub(super) fn run(
        &mut self,
        words: u32,
        last_mask: u32,
        t: &[u32],
        f: &[u32],
    ) -> Option<[u32; 4]> {
        let n = words as usize;
        if words == 0 || words > self.cap_words || t.len() != n || f.len() != n {
            return None;
        }
        wait_submit(&self.dev, self.fence)?;
        self.staging_t.write_bytes(bytemuck::cast_slice(t));
        self.staging_f.write_bytes(bytemuck::cast_slice(f));
        self.params
            .write_bytes(bytemuck::cast_slice(&[words, last_mask]));
        submit_marker(&self.dev, self.queue, self.fence, self.cmd, &self.marker)?;
        let out = read_words(&self.staging_out, 4);
        Some([out[0], out[1], out[2], out[3]])
    }
}

impl Drop for CountsPlan {
    fn drop(&mut self) {
        // SAFETY: 销毁命令缓冲/资源前等最后一次提交完成。
        unsafe {
            let _ = self.dev.wait_for_fences(&[self.fence], true, u64::MAX);
        }
    }
}
