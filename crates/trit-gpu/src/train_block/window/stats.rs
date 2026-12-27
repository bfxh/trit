//! GPU-resident loss statistics and deferred checkpoint for the resident window.
//!
//! `StatsWindow` folds every step loss into a device accumulator instead of
//! mapping one readback per step; the host only waits when `maybe_sync` says so.
//! `TrainingWindow::finish_async` submits the small-parameter checkpoint copy
//! with the last step and leaves the blocking wait to `PendingCheckpoint::wait`.
use super::{
    super::{HostAdam, small::Small},
    TrainingWindow,
};
use std::sync::mpsc::{self, Receiver, TryRecvError};
use wgpu::{Buffer, BufferUsages as U, CommandEncoder, ComputePipeline, SubmissionIndex};

/// Aggregate of every step since the previous sync.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct StatsSnapshot {
    pub steps: u32,
    pub sum: f32,
    pub mean: f32,
    pub rms: f32,
}

struct LossAccum {
    pipeline: ComputePipeline,
    bind: wgpu::BindGroup,
    acc: Buffer,
    stage: Buffer,
    rx: Receiver<Result<(), wgpu::BufferAsyncError>>,
    tx: mpsc::SyncSender<Result<(), wgpu::BufferAsyncError>>,
}
impl LossAccum {
    fn new(device: &wgpu::Device, queue: &wgpu::Queue, loss: &Buffer) -> Self {
        let buffer = |label, size, usage| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size,
                usage,
                mapped_at_creation: false,
            })
        };
        let acc = buffer("loss-acc", 16, U::STORAGE | U::COPY_SRC | U::COPY_DST);
        let stage = buffer("loss-acc-stage", 16, U::MAP_READ | U::COPY_DST);
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("loss-stats"),
            source: wgpu::ShaderSource::Wgsl(include_str!("loss_stats.wgsl").into()),
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("loss-stats"),
            layout: None,
            module: &module,
            entry_point: Some("acc_loss"),
            compilation_options: Default::default(),
            cache: None,
        });
        let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("loss-stats"),
            layout: &pipeline.get_bind_group_layout(0),
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: loss.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: acc.as_entire_binding(),
                },
            ],
        });
        queue.write_buffer(&acc, 0, bytemuck::cast_slice(&[0f32; 4]));
        let (tx, rx) = mpsc::sync_channel(1);
        Self {
            pipeline,
            bind,
            acc,
            stage,
            rx,
            tx,
        }
    }
    fn encode(&self, enc: &mut CommandEncoder) {
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(1, 1, 1);
    }
    /// Copies the accumulator out, resets it to zero and returns (sum, sum_sq, count).
    fn take(&mut self, device: &wgpu::Device, queue: &wgpu::Queue) -> (f32, f32, f32) {
        let mut enc = device.create_command_encoder(&Default::default());
        enc.copy_buffer_to_buffer(&self.acc, 0, &self.stage, 0, 16);
        let tx = self.tx.clone();
        enc.map_buffer_on_submit(&self.stage, wgpu::MapMode::Read, .., move |r| {
            let _ = tx.send(r);
        });
        let index = queue.submit([enc.finish()]);
        device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(index),
                timeout: None,
            })
            .expect("stats poll");
        self.rx.recv().expect("stats callback").expect("stats map");
        let view = self.stage.slice(..).get_mapped_range().expect("stats view");
        let v: &[f32] = bytemuck::cast_slice(&view);
        let out = (v[0], v[1], v[2]);
        drop(view);
        self.stage.unmap();
        queue.write_buffer(&self.acc, 0, bytemuck::cast_slice(&[0f32; 4]));
        out
    }
}

/// Resident training window whose losses are reduced on device.
pub struct StatsWindow<'a, 'g> {
    inner: TrainingWindow<'a, 'g>,
    acc: LossAccum,
    every: usize,
    pending_steps: usize,
    last: Option<SubmissionIndex>,
}
impl<'a, 'g> StatsWindow<'a, 'g> {
    /// Wrap a fresh window; `every` is the number of steps between host syncs.
    pub fn new(inner: TrainingWindow<'a, 'g>, every: usize) -> Self {
        assert!(every > 0, "stats window interval must be positive");
        let tr = &*inner.trainer;
        let acc = LossAccum::new(&tr.device, &tr.queue, inner.graph.loss_buffer());
        Self {
            inner,
            acc,
            every,
            pending_steps: 0,
            last: None,
        }
    }
    /// Steps folded on device but not yet returned by a sync.
    pub fn pending(&self) -> usize {
        self.pending_steps
    }
    /// Submit one step without any host readback. Returns false when empty.
    pub fn try_submit(&mut self, x: &[f32], target: &[f32]) -> bool {
        if self.inner.free.is_empty() {
            return false;
        }
        let tr = &mut *self.inner.trainer;
        let n = tr.cfg.tokens * tr.cfg.d_model;
        assert_eq!(x.len(), n);
        assert_eq!(target.len(), n);
        let stage = &self.inner.free.front().unwrap().stage;
        tr.sync_lr();
        let mut enc = tr.device.create_command_encoder(&Default::default());
        let weights = tr.proj.each_ref().map(|p| (p.aw.w_buffer(), &p.s_buf));
        self.inner
            .graph
            .encode(&tr.block, &mut enc, weights, x, target, stage);
        {
            let mut pass = enc.begin_compute_pass(&Default::default());
            pass.set_pipeline(&self.inner.projection);
            for (p, bind) in tr.proj.iter_mut().zip(&self.inner.bindings) {
                p.aw.encode_projection(&mut pass, bind);
            }
        }
        Small::encode(&self.inner.small, tr, &mut enc);
        self.acc.encode(&mut enc);
        let index = tr.queue.submit([enc.finish()]);
        self.last = Some(index);
        self.inner.dirty = true;
        self.inner.trainer.steps += 1;
        self.pending_steps += 1;
        true
    }
    /// Block on the last submission, read and reset the device accumulator.
    pub fn sync_stats(&mut self) -> StatsSnapshot {
        let tr = &mut *self.inner.trainer;
        if let Some(id) = self.last.take() {
            tr.device
                .poll(wgpu::PollType::Wait {
                    submission_index: Some(id),
                    timeout: None,
                })
                .expect("stats poll");
        }
        let (sum, sq, n) = self.acc.take(&tr.device, &tr.queue);
        let steps = n.round() as u32;
        self.pending_steps = 0;
        let inv = if steps > 0 { 1.0 / n } else { 0.0 };
        StatsSnapshot {
            steps,
            sum,
            mean: sum * inv,
            rms: (sq * inv).max(0.0).sqrt(),
        }
    }
    /// Sync only once `every` steps accumulated; None otherwise.
    pub fn maybe_sync(&mut self) -> Option<StatsSnapshot> {
        if self.pending_steps >= self.every {
            Some(self.sync_stats())
        } else {
            None
        }
    }
    /// Close the window; the checkpoint waits for the host.
    pub fn finish(self) {
        self.inner.finish();
    }
    /// Close the window; the checkpoint copy is already queued on device.
    pub fn finish_async(self) -> PendingCheckpoint<'a, 'g> {
        self.inner.finish_async()
    }
}

/// In-flight small-parameter checkpoint. Dropping it blocks until restored.
pub struct PendingCheckpoint<'a, 'g> {
    win: Option<TrainingWindow<'a, 'g>>,
    stage: Buffer,
    rx: Receiver<Result<(), wgpu::BufferAsyncError>>,
    index: SubmissionIndex,
}
impl<'a, 'g> PendingCheckpoint<'a, 'g> {
    pub fn submission(&self) -> &SubmissionIndex {
        &self.index
    }
    /// Non-blocking: poll once and restore the trainer if the copy completed.
    pub fn is_ready(&mut self) -> bool {
        let Some(win) = self.win.as_ref() else {
            return true;
        };
        win.trainer.device.poll(wgpu::PollType::Poll).ok();
        match self.rx.try_recv() {
            Ok(r) => {
                r.expect("checkpoint map");
                self.restore();
                true
            }
            Err(TryRecvError::Empty) => false,
            Err(_) => panic!("checkpoint callback disconnected"),
        }
    }
    /// Block until the checkpoint copy lands and restore the host trainer refs.
    pub fn wait(mut self) {
        self.wait_inner();
    }
    fn wait_inner(&mut self) {
        if self.win.is_none() {
            return;
        }
        let (device, submission) = {
            let win = self.win.as_ref().unwrap();
            (win.trainer.device.clone(), self.index.clone())
        };
        device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(submission),
                timeout: None,
            })
            .expect("checkpoint poll");
        self.rx
            .recv()
            .expect("checkpoint callback")
            .expect("checkpoint map");
        self.restore();
    }
    fn restore(&mut self) {
        let Some(mut win) = self.win.take() else {
            return;
        };
        let tr = &mut *win.trainer;
        let steps = tr.steps;
        let view = self
            .stage
            .slice(..)
            .get_mapped_range()
            .expect("checkpoint view");
        let mut data = bytemuck::cast_slice::<u8, f32>(&view);
        let mut restore = |w: &mut [f32], a: &mut HostAdam| {
            let n = w.len();
            w.copy_from_slice(&data[..n]);
            a.restore(steps, &data[n..2 * n], &data[2 * n..3 * n]);
            data = &data[3 * n..];
        };
        for p in &mut tr.proj {
            restore(&mut p.s, &mut p.as_);
        }
        restore(&mut tr.gain1, &mut tr.a_g1);
        restore(&mut tr.bias1, &mut tr.a_b1);
        restore(&mut tr.gain2, &mut tr.a_g2);
        restore(&mut tr.bias2, &mut tr.a_b2);
        tr.update_submission = None;
        drop(restore);
        drop(view);
        self.stage.unmap();
        win.dirty = false;
        drop(win);
    }
}
impl Drop for PendingCheckpoint<'_, '_> {
    fn drop(&mut self) {
        if self.win.is_some() {
            self.wait_inner();
        }
    }
}

impl<'a, 'g> TrainingWindow<'a, 'g> {
    /// Submit the small-parameter checkpoint copy with the last step and return
    /// before it lands; `wait` (or drop) blocks and restores the host trainer.
    pub fn finish_async(mut self) -> PendingCheckpoint<'a, 'g> {
        let tr = &mut *self.trainer;
        let size: u64 = self.small.iter().map(|s| s.w.size() * 3).sum();
        let stage = tr.device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-window-pending"),
            size,
            usage: U::COPY_DST | U::MAP_READ,
            mapped_at_creation: false,
        });
        let mut enc = tr.device.create_command_encoder(&Default::default());
        let mut offset = 0u64;
        for s in &self.small {
            for b in [&s.w, &s.m, &s.v] {
                enc.copy_buffer_to_buffer(b, 0, &stage, offset, b.size());
                offset += b.size();
            }
        }
        let (tx, rx) = mpsc::sync_channel(1);
        enc.map_buffer_on_submit(&stage, wgpu::MapMode::Read, .., move |r| {
            let _ = tx.send(r);
        });
        let index = tr.queue.submit([enc.finish()]);
        self.dirty = false;
        PendingCheckpoint {
            win: Some(self),
            stage,
            rx,
            index,
        }
    }
}
