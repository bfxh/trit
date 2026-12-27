//! 推理读回等待：短等待轮询贴住 GPU 完成时刻，避免阻塞等待的调度迟到。

use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};
use wgpu::{Device, PollError, PollStatus, PollType, SubmissionIndex};

/// 超过 2ms 仍未完成则退回阻塞等待，避免异常时长期占用 CPU。
pub(super) fn wait_ready(
    dev: &Device,
    sub: SubmissionIndex,
    ready: &AtomicBool,
) -> Result<PollStatus, PollError> {
    let start = Instant::now();
    let mut spins = 0u32;
    loop {
        let status = dev.poll(PollType::Poll)?;
        if ready.load(Ordering::Acquire) {
            return Ok(status);
        }
        spins = spins.wrapping_add(1);
        if spins & 0x3f == 0 && start.elapsed() > Duration::from_millis(2) {
            return dev.poll(PollType::Wait {
                submission_index: Some(sub),
                timeout: None,
            });
        }
        std::thread::yield_now();
    }
}
