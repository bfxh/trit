//! 复用同一条队列上的权重、激活与输出；每个在途帧只独占一个回读槽。

use super::{Wf32Kernel, Wf32Plan};
use std::collections::VecDeque;
use std::sync::mpsc::{self, TryRecvError};

type Mapped = Result<(), wgpu::BufferAsyncError>;

struct Slot {
    buffer: wgpu::Buffer,
    sent: mpsc::SyncSender<Mapped>,
    ready: mpsc::Receiver<Mapped>,
    submission: Option<wgpu::SubmissionIndex>,
}

/// 单生产者 FIFO。前 `pending` 个槽在途，其余可写。丢弃流也会丢弃未取结果。
pub struct Wf32Stream<'g> {
    plan: Wf32Plan<'g>,
    slots: VecDeque<Slot>,
    pending: usize,
    kernel: Wf32Kernel,
}

impl<'g> Wf32Plan<'g> {
    /// 转为固定权重的帧流。`depth` 必须大于零；每增加一槽占用 `4*m*n` 字节。
    pub fn into_stream(self, depth: usize, kernel: Option<Wf32Kernel>) -> Wf32Stream<'g> {
        assert!(depth > 0, "WF32 stream depth must be positive");
        let slots = (0..depth)
            .map(|i| {
                let buffer = if i == 0 {
                    self.staging.clone()
                } else {
                    self.gpu.device.create_buffer(&wgpu::BufferDescriptor {
                        label: Some("wf32-stream"),
                        size: self.out.size(),
                        usage: self.staging.usage(),
                        mapped_at_creation: false,
                    })
                };
                let (sent, ready) = mpsc::sync_channel(1);
                Slot {
                    buffer,
                    sent,
                    ready,
                    submission: None,
                }
            })
            .collect();
        Wf32Stream {
            slots,
            pending: 0,
            kernel: self.kernel_for(kernel),
            plan: self,
        }
    }
}

impl Wf32Stream<'_> {
    /// 已提交但尚未取出的帧数（包括已映射的帧）。
    pub fn pending(&self) -> usize {
        self.pending
    }

    /// 满时返回 false，不写激活。成功时已提交计算和快照，不等待 GPU 完成。
    #[must_use]
    pub fn try_submit(&mut self, activations: &[f32]) -> bool {
        let Some(slot) = self.slots.get_mut(self.pending) else {
            return false;
        };
        let plan = &self.plan;
        plan.set_activations(activations);
        let mut encoder = plan.gpu.device.create_command_encoder(&Default::default());
        plan.encode_compute(&mut encoder, self.kernel, plan.grid(self.kernel));
        // 同一 submit 内先做快照；下一帧可以复用 b/out，但不能覆盖该槽。
        encoder.copy_buffer_to_buffer(&plan.out, 0, &slot.buffer, 0, plan.out.size());
        let sent = slot.sent.clone();
        encoder.map_buffer_on_submit(&slot.buffer, wgpu::MapMode::Read, .., move |result| {
            let _ = sent.try_send(result);
        });
        slot.submission = Some(plan.gpu.queue.submit([encoder.finish()]));
        self.pending += 1;
        true
    }

    /// 非阻塞取队首。空或尚未完成时返回 false，保留 out。映射失败时消费该帧并报错。
    pub fn try_read_into(&mut self, out: &mut Vec<f32>) -> Result<bool, wgpu::BufferAsyncError> {
        self.read_into(out, false)
    }

    /// 原生后端只等队首的 submission。空队列返回 false；映射失败时消费该帧并报错。
    #[cfg(not(target_arch = "wasm32"))]
    pub fn wait_into(&mut self, out: &mut Vec<f32>) -> Result<bool, wgpu::BufferAsyncError> {
        self.read_into(out, true)
    }

    fn read_into(
        &mut self,
        out: &mut Vec<f32>,
        wait: bool,
    ) -> Result<bool, wgpu::BufferAsyncError> {
        if self.pending == 0 {
            return Ok(false);
        }
        let front = &self.slots[0];
        let result = match front.ready.try_recv() {
            Ok(result) => result,
            Err(TryRecvError::Empty) => {
                let mode = if wait {
                    wgpu::PollType::Wait {
                        submission_index: front.submission.clone(),
                        timeout: None,
                    }
                } else {
                    wgpu::PollType::Poll
                };
                self.plan.gpu.device.poll(mode).expect("poll WF32 stream");
                if wait {
                    front.ready.recv().expect("live slot")
                } else {
                    let Ok(result) = front.ready.try_recv() else {
                        return Ok(false);
                    };
                    result
                }
            }
            Err(TryRecvError::Disconnected) => unreachable!("slot owns sender"),
        };
        if result.is_ok() {
            read_mapped(&front.buffer, out);
        }
        self.slots.rotate_left(1);
        self.pending -= 1;
        result.map(|()| true)
    }
}

pub(super) fn read_mapped(buffer: &wgpu::Buffer, out: &mut Vec<f32>) {
    let view = buffer
        .slice(..)
        .get_mapped_range()
        .expect("mapped WF32 output");
    out.clear();
    out.extend(
        view.as_chunks::<4>()
            .0
            .iter()
            .map(|bytes| f32::from_le_bytes(*bytes)),
    );
    drop(view);
    buffer.unmap();
}
