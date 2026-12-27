use crate::RawCfg;
use crate::vk::*;
use ash::vk;

/// 持有一份原生命令缓冲与其自建 Vulkan 资源。
pub struct RawInfer {
    _pipes: Vec<Pipe>,
    _desc: DescPool,
    _cmd_pool: CmdPool,
    _fence: Fence,
    cmd: vk::CommandBuffer,
    queue: vk::Queue,
    dev: ash::Device,
    fence: vk::Fence,
    _uniforms: Vec<Buf>,
    _part: Buf,
    staging_in: Buf,
    staging_out: Buf,
    marker: Buf,
    cache: Vec<Vec<f32>>,
    in_len: usize,
    out_len: usize,
    scale_bufs: [wgpu::Buffer; 6],
    ln_bufs: [wgpu::Buffer; 4],
}

impl RawInfer {
    /// 尝试建立原生 Vulkan 路径；任何前置条件不满足或驱动拒绝都返回 `None` 安全回退。
    pub fn new(cfg: &RawCfg<'_>) -> Option<Self> {
        if cfg.tokens == 0
            || cfg.d == 0
            || cfg.f == 0
            || cfg.dh == 0
            || cfg.bh == 0
            || cfg.seq == 0
            || cfg.d % 4 != 0
            || cfg.f % 32 != 0
        {
            return None;
        }
        let mut pipes = Vec::with_capacity(7);
        // SAFETY: wgpu 设备/实例存活，hal 取出的 raw 句柄只在本次构造及 RawInfer 生命周期内使用。
        let dev_guard = unsafe { cfg.device.as_hal::<wgpu::hal::api::Vulkan>() }?;
        let inst_guard = unsafe { cfg.instance.as_hal::<wgpu::hal::api::Vulkan>() }?;
        let dev = dev_guard.raw_device().clone();
        let phys = dev_guard.raw_physical_device();
        let queue = dev_guard.raw_queue();
        let raw_inst = inst_guard.shared_instance().raw_instance();
        let props = unsafe { raw_inst.get_physical_device_memory_properties(phys) };
        let fams = unsafe { raw_inst.get_physical_device_queue_family_properties(phys) };
        let mut family = None;
        'search: for (fi, f) in fams.iter().enumerate() {
            for qi in 0..f.queue_count {
                let q = unsafe { dev.get_device_queue(fi as u32, qi) };
                if q == queue {
                    family = Some(fi as u32);
                    break 'search;
                }
            }
        }
        let family = family?;
        let t = cfg.tokens;
        let d = cfg.d;
        let f = cfg.f;
        let bytes = u64::from(t) * u64::from(d) * 4;
        let staging_in = Buf::new(
            &dev,
            &props,
            bytes,
            vk::BufferUsageFlags::TRANSFER_SRC,
            true,
        )?;
        let staging_out = Buf::new(
            &dev,
            &props,
            bytes,
            vk::BufferUsageFlags::TRANSFER_DST,
            true,
        )?;
        let marker = Buf::new(&dev, &props, 4, vk::BufferUsageFlags::TRANSFER_DST, true)?;
        unsafe { std::ptr::write_volatile(marker.mapped as *mut u32, 0) };
        let mut uniforms = Vec::new();
        let mut plan = |words: &[u32]| add_uniform(&dev, &props, &mut uniforms, words);
        let ln_p = plan(&[t, d, d.div_ceil(32) * 32, 0, 1e-5f32.to_bits(), 0, 0, 0])?;
        let qkv_p = plan(&[d, t, d, d.div_ceil(32), cfg.dh, 0, 0, 0])?;
        let att_p = plan(&[
            cfg.bh,
            cfg.seq,
            cfg.attn_d,
            cfg.causal as u32,
            0,
            0,
            0,
            0,
            cfg.attn_scale.to_bits(),
            0,
            0,
            0,
        ])?;
        let epi_o_p = plan(&[d, t, d, d.div_ceil(32), 2, d, 0, 0])?;
        let epi_w1_p = plan(&[f, t, d, d.div_ceil(32), 1, f, 0, 0])?;
        let words5 = f.div_ceil(32);
        let splits = words5.min(4);
        let w3_p = plan(&[d, t, f, words5, words5.div_ceil(splits), splits, 0, 0])?;
        let part_bytes = u64::from(splits) * u64::from(t) * u64::from(d) * 4;
        let part = Buf::new(
            &dev,
            &props,
            part_bytes,
            vk::BufferUsageFlags::STORAGE_BUFFER,
            false,
        )?;
        let pool = DescPool {
            dev: dev.clone(),
            pool: unsafe {
                dev.create_descriptor_pool(
                    &vk::DescriptorPoolCreateInfo::default()
                        .max_sets(16)
                        .pool_sizes(&[
                            vk::DescriptorPoolSize {
                                ty: vk::DescriptorType::UNIFORM_BUFFER,
                                descriptor_count: 16,
                            },
                            vk::DescriptorPoolSize {
                                ty: vk::DescriptorType::STORAGE_BUFFER,
                                descriptor_count: 64,
                            },
                        ]),
                    None,
                )
            }
            .ok()?,
        };
        let cmd_pool = CmdPool {
            dev: dev.clone(),
            pool: unsafe {
                dev.create_command_pool(
                    &vk::CommandPoolCreateInfo::default().queue_family_index(family),
                    None,
                )
            }
            .ok()?,
        };
        let fence = Fence {
            dev: dev.clone(),
            f: unsafe {
                dev.create_fence(
                    &vk::FenceCreateInfo::default().flags(vk::FenceCreateFlags::SIGNALED),
                    None,
                )
            }
            .ok()?,
        };
        let fence_handle = fence.f;
        let cmd = unsafe {
            dev.allocate_command_buffers(
                &vk::CommandBufferAllocateInfo::default()
                    .command_pool(cmd_pool.pool)
                    .level(vk::CommandBufferLevel::PRIMARY)
                    .command_buffer_count(1),
            )
        }
        .ok()?
        .into_iter()
        .next()?;
        let ln_x = raw_bind(cfg.ln1[0])?;
        let ln1_set = vec![
            ln_p,
            ln_x,
            raw_bind(cfg.ln1[1])?,
            raw_bind(cfg.ln1[2])?,
            raw_bind(cfg.ln1[3])?,
            raw_bind(cfg.ln1[4])?,
            raw_bind(cfg.ln1[5])?,
            raw_bind(cfg.proj[0].b)?,
        ];
        let b0 = raw_bind(cfg.proj[0].b)?;
        let mut qkv_sets = Vec::with_capacity(3);
        for i in 0..3 {
            qkv_sets.push(vec![
                raw_bind(cfg.proj[i].ap)?,
                raw_bind(cfg.proj[i].an)?,
                b0,
                raw_bind(cfg.qkv_out[i])?,
                qkv_p,
                raw_bind(cfg.scales[i])?,
            ]);
        }
        let att_set = vec![
            att_p,
            raw_bind(cfg.qkv_out[0])?,
            raw_bind(cfg.qkv_out[1])?,
            raw_bind(cfg.qkv_out[2])?,
            raw_bind(cfg.proj[3].b)?,
        ];
        let o_set = vec![
            raw_bind(cfg.proj[3].ap)?,
            raw_bind(cfg.proj[3].an)?,
            raw_bind(cfg.proj[3].b)?,
            raw_bind(cfg.ln2_x)?,
            epi_o_p,
            raw_bind(cfg.scales[3])?,
            ln_x,
        ];
        let w1_set = vec![
            raw_bind(cfg.proj[4].ap)?,
            raw_bind(cfg.proj[4].an)?,
            raw_bind(cfg.proj[4].b)?,
            raw_bind(cfg.proj[5].b)?,
            epi_w1_p,
            raw_bind(cfg.scales[4])?,
            raw_bind(cfg.ln2_x)?,
        ];
        let ln2_set = vec![
            ln_p,
            raw_bind(cfg.ln2_x)?,
            raw_bind(cfg.ln2_gain)?,
            raw_bind(cfg.ln2_bias)?,
            raw_bind(cfg.proj[4].b)?,
        ];
        let part_b = Bind {
            buf: part.handle(),
            range: part_bytes,
        };
        let w3s_set = vec![
            w3_p,
            raw_bind(cfg.proj[5].ap)?,
            raw_bind(cfg.proj[5].an)?,
            raw_bind(cfg.proj[5].b)?,
            part_b,
        ];
        let w3r_set = vec![
            w3_p,
            part_b,
            raw_bind(cfg.scales[5])?,
            raw_bind(cfg.ln2_x)?,
            ln_x,
        ];
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/ln_proj.wgsl"),
            "ln_pack_fwd",
            LN1_L,
            &[ln1_set],
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_qkv_epilogue.wgsl"),
            "main_qkv",
            QKV_L,
            &qkv_sets,
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_attn.wgsl"),
            "direct_attn_forward",
            SMALL_L,
            &[att_set],
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_epilogue.wgsl"),
            "main_epi",
            EPI_L,
            &[o_set, w1_set],
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_ln2_tok.wgsl"),
            "ln2_tok",
            SMALL_L,
            &[ln2_set],
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_w3_split.wgsl"),
            "main_w3s",
            SMALL_L,
            &[w3s_set],
        )?);
        pipes.push(Pipe::new(
            &dev,
            pool.pool,
            include_str!("../../trit-gpu/src/resident_w3_reduce.wgsl"),
            "main_w3r",
            SMALL_L,
            &[w3r_set],
        )?);
        // SAFETY: 命令缓冲全新分配，所有缓冲/描述符由本结构持有；整段只录制一次。
        unsafe {
            dev.begin_command_buffer(cmd, &vk::CommandBufferBeginInfo::default())
                .ok()?;
            let copy = [vk::BufferCopy::default().size(bytes)];
            let cp = vk::PipelineStageFlags::TRANSFER;
            let cs = vk::PipelineStageFlags::COMPUTE_SHADER;
            let aw = vk::AccessFlags::SHADER_WRITE;
            let arw = vk::AccessFlags::SHADER_READ | vk::AccessFlags::SHADER_WRITE;
            dev.cmd_copy_buffer(cmd, staging_in.handle(), ln_x.buf, &copy);
            barrier(
                &dev,
                cmd,
                cp,
                vk::AccessFlags::TRANSFER_WRITE,
                cs,
                vk::AccessFlags::SHADER_READ,
            );
            dispatch(&dev, cmd, &pipes[0], 0, (t, 1, 1));
            barrier(&dev, cmd, cs, aw, cs, arw);
            let qg = (t.div_ceil(32), d.div_ceil(64), 1);
            for s in 0..3 {
                dispatch(&dev, cmd, &pipes[1], s, qg);
            }
            barrier(&dev, cmd, cs, aw, cs, arw);
            dispatch(&dev, cmd, &pipes[2], 0, (cfg.seq.div_ceil(16), cfg.bh, 1));
            barrier(&dev, cmd, cs, aw, cs, arw);
            dispatch(&dev, cmd, &pipes[3], 0, (t.div_ceil(32), d.div_ceil(64), 1));
            barrier(&dev, cmd, cs, aw, cs, arw);
            dispatch(&dev, cmd, &pipes[4], 0, (t, 1, 1));
            barrier(&dev, cmd, cs, aw, cs, arw);
            dispatch(&dev, cmd, &pipes[3], 1, (t.div_ceil(32), f.div_ceil(64), 1));
            barrier(&dev, cmd, cs, aw, cs, arw);
            dispatch(
                &dev,
                cmd,
                &pipes[5],
                0,
                (t.div_ceil(32), d.div_ceil(64), splits),
            );
            barrier(&dev, cmd, cs, aw, cs, arw);
            let total = t * (d / 4);
            dispatch(&dev, cmd, &pipes[6], 0, (total.div_ceil(256), 1, 1));
            barrier(&dev, cmd, cs, aw, cp, vk::AccessFlags::TRANSFER_READ);
            dev.cmd_copy_buffer(cmd, ln_x.buf, staging_out.handle(), &copy);
            barrier(
                &dev,
                cmd,
                cp,
                vk::AccessFlags::TRANSFER_WRITE,
                cp,
                vk::AccessFlags::TRANSFER_WRITE,
            );
            dev.cmd_fill_buffer(cmd, marker.buf, 0, 4, 1);
            dev.end_command_buffer(cmd).ok()?;
        }
        let scale_bufs = std::array::from_fn(|i| cfg.scales[i].clone());
        let ln_bufs = [
            cfg.ln1[1].clone(),
            cfg.ln1[2].clone(),
            cfg.ln2_gain.clone(),
            cfg.ln2_bias.clone(),
        ];
        Some(Self {
            _pipes: pipes,
            _desc: pool,
            _cmd_pool: cmd_pool,
            _fence: fence,
            cmd,
            queue,
            dev,
            fence: fence_handle,
            _uniforms: uniforms,
            _part: part,
            staging_in,
            staging_out,
            marker,
            cache: (0..10).map(|_| Vec::new()).collect(),
            in_len: (t * d) as usize,
            out_len: (t * d) as usize,
            scale_bufs,
            ln_bufs,
        })
    }

    fn sync_params(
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

    /// 稳态单次推理：写映射输入 → 提交已录制命令缓冲 → 轮询完成标记 → 拷贝输出。
    /// 返回前不等待 fence，下一次提交前再确认上一轮 fence 已信号，从而把 fence 尾部延迟
    /// 与输出拷贝及下一轮准备重叠；若标记在自旋上限内未出现则安全回退到阻塞 fence 等待。
    pub fn infer(
        &mut self,
        queue: &wgpu::Queue,
        device: &wgpu::Device,
        scales: [&[f32]; 6],
        lns: [&[f32]; 4],
        x: &[f32],
        into: Option<&mut Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        if x.len() != self.in_len {
            return None;
        }
        // 上一轮命令缓冲可能在本次返回后 fence 才信号；复用前确认已完整完成。
        // SAFETY: 只观察上一轮提交的 fence；初始 fence 已 SIGNALED。
        unsafe {
            loop {
                match self.dev.wait_for_fences(&[self.fence], true, 0) {
                    Ok(()) => break,
                    Err(vk::Result::TIMEOUT) => std::hint::spin_loop(),
                    Err(_) => return None,
                }
            }
        }
        self.sync_params(queue, device, scales, lns);
        self.staging_in
            .write_bytes(bytemuck::cast_slice::<f32, u8>(x));
        let cmds = [self.cmd];
        let submit = [vk::SubmitInfo::default().command_buffers(&cmds)];
        unsafe { std::ptr::write_volatile(self.marker.mapped as *mut u32, 0) };
        std::sync::atomic::fence(std::sync::atomic::Ordering::Release);
        // SAFETY: 同一队列复用永久命令缓冲；上一轮 fence 已确认信号，无并发提交。
        unsafe {
            self.dev.reset_fences(&[self.fence]).ok()?;
            self.dev
                .queue_submit(self.queue, &submit, self.fence)
                .ok()?;
        }
        let mut seen = false;
        let mut spins = 0u32;
        while spins < 2_000_000 {
            if unsafe { std::ptr::read_volatile(self.marker.mapped as *const u32) } == 1 {
                seen = true;
                break;
            }
            spins += 1;
            std::hint::spin_loop();
        }
        std::sync::atomic::fence(std::sync::atomic::Ordering::Acquire);
        if !seen {
            // 自旋超时（极端调度停顿）：阻塞等待 fence，仍保证输出完整。
            unsafe {
                self.dev
                    .wait_for_fences(&[self.fence], true, u64::MAX)
                    .ok()?
            };
        }
        // SAFETY: 完成标记写入前有 transfer→transfer 屏障，此时 staging_out 已写完且映射一致。
        let out = unsafe {
            std::slice::from_raw_parts(self.staging_out.mapped as *const f32, self.out_len)
        };
        Some(match into {
            Some(dst) => {
                dst.clear();
                dst.extend_from_slice(out);
                Vec::new()
            }
            None => vec![out.to_vec()],
        })
    }
}

impl Drop for RawInfer {
    fn drop(&mut self) {
        // SAFETY: 返回前可能尚未等待 fence；销毁命令缓冲/资源前等最后一次提交完成。
        unsafe {
            let _ = self.dev.wait_for_fences(&[self.fence], true, u64::MAX);
        }
    }
}
