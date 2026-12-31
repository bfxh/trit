//! 原生命令缓冲的一次性录制：输入上传、各内核派发、分块回读与完成标记。

use super::super::vk::*;
use super::out::OutEvs;
use ash::vk;

/// 把整段前向录制进 `cmd`，返回前结束录制。
///
/// # Safety
/// 调用方保证 `cmd` 可录制、所有缓冲与描述符存活且由 `RawInfer` 持有。
#[allow(clippy::too_many_arguments)]
pub(super) unsafe fn record(
    dev: &ash::Device,
    cmd: vk::CommandBuffer,
    pipes: &[Pipe],
    t: u32,
    d: u32,
    f: u32,
    bh: u32,
    seq: u32,
    splits: u32,
    bytes: u64,
    ln_x: vk::Buffer,
    staging_in: vk::Buffer,
    staging_out: vk::Buffer,
    marker: vk::Buffer,
    events: &OutEvs,
) -> Option<()> {
    unsafe {
        dev.begin_command_buffer(cmd, &vk::CommandBufferBeginInfo::default())
            .ok()?;
        let copy = [vk::BufferCopy::default().size(bytes)];
        let cp = vk::PipelineStageFlags::TRANSFER;
        let cs = vk::PipelineStageFlags::COMPUTE_SHADER;
        let aw = vk::AccessFlags::SHADER_WRITE;
        let arw = vk::AccessFlags::SHADER_READ | vk::AccessFlags::SHADER_WRITE;
        dev.cmd_copy_buffer(cmd, staging_in, ln_x, &copy);
        barrier(
            dev,
            cmd,
            cp,
            vk::AccessFlags::TRANSFER_WRITE,
            cs,
            vk::AccessFlags::SHADER_READ,
        );
        dispatch(dev, cmd, &pipes[0], 0, (t, 1, 1));
        barrier(dev, cmd, cs, aw, cs, arw);
        let qg = (t.div_ceil(32), d.div_ceil(64), 1);
        for s in 0..3 {
            dispatch(dev, cmd, &pipes[1], s, qg);
        }
        barrier(dev, cmd, cs, aw, cs, arw);
        dispatch(dev, cmd, &pipes[2], 0, (bh, seq.div_ceil(16), 1));
        barrier(dev, cmd, cs, aw, cs, arw);
        dispatch(dev, cmd, &pipes[3], 0, (t.div_ceil(32), d.div_ceil(64), 1));
        barrier(dev, cmd, cs, aw, cs, arw);
        dispatch(dev, cmd, &pipes[4], 0, (t, 1, 1));
        barrier(dev, cmd, cs, aw, cs, arw);
        dispatch(dev, cmd, &pipes[3], 1, (t.div_ceil(32), f.div_ceil(64), 1));
        barrier(dev, cmd, cs, aw, cs, arw);
        dispatch(
            dev,
            cmd,
            &pipes[5],
            0,
            (t.div_ceil(32), d.div_ceil(64), splits),
        );
        barrier(dev, cmd, cs, aw, cs, arw);
        let total = t * (d / 4);
        dispatch(dev, cmd, &pipes[6], 0, (total.div_ceil(256), 1, 1));
        barrier(dev, cmd, cs, aw, cp, vk::AccessFlags::TRANSFER_READ);
        let ch = bytes / 4;
        for c in 0..4u64 {
            let off = c * ch;
            let cp_c = [vk::BufferCopy {
                src_offset: off,
                dst_offset: off,
                size: if c == 3 { bytes - off } else { ch },
            }];
            dev.cmd_copy_buffer(cmd, ln_x, staging_out, &cp_c);
            barrier(
                dev,
                cmd,
                cp,
                vk::AccessFlags::TRANSFER_WRITE,
                cp,
                vk::AccessFlags::TRANSFER_WRITE,
            );
            dev.cmd_set_event(cmd, events.raw(c as usize), cp);
            dev.cmd_fill_buffer(cmd, marker, c * 4, 4, 1);
        }
        dev.end_command_buffer(cmd).ok()?;
    }
    Some(())
}
