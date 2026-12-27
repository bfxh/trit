use super::{Trainer, small::Small};
use crate::block::training::Training;
use std::{
    collections::VecDeque,
    sync::mpsc::{self, Receiver, SyncSender, TryRecvError},
};
pub mod stats;
struct Slot {
    stage: wgpu::Buffer,
    tx: SyncSender<Result<(), wgpu::BufferAsyncError>>,
    rx: Receiver<Result<(), wgpu::BufferAsyncError>>,
}
/// Keep a window open across batches. Slots belong to `free` or `busy`, never
/// both. Scratch and weights are ordered by a single GPU queue; only mapped
/// readbacks must be distinct for every unconsumed submission.
pub struct TrainingWindow<'a, 'g> {
    trainer: &'a mut Trainer<'g>,
    graph: Training,
    small: Vec<Small>,
    projection: wgpu::ComputePipeline,
    bindings: [wgpu::BindGroup; 6],
    free: VecDeque<Slot>,
    busy: VecDeque<(Slot, wgpu::SubmissionIndex)>,
    dirty: bool,
}
impl<'g> Trainer<'g> {
    /// A bounded FIFO of resident training steps. Closing it synchronizes small
    /// parameters and moments once; use `train_step` if you also need outputs.
    pub fn training_window(&mut self, depth: usize) -> TrainingWindow<'_, 'g> {
        assert!(depth > 0, "training window must have positive depth");
        let graph = Training::new(&self.block);
        let free = (0..depth)
            .map(|_| {
                let (tx, rx) = mpsc::sync_channel(1);
                let stage = self.device.create_buffer(&wgpu::BufferDescriptor {
                    label: Some("loss-slot"),
                    size: 4,
                    usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
                    mapped_at_creation: false,
                });
                Slot { stage, tx, rx }
            })
            .collect();
        let small = Small::new(self, &graph);
        let module = self
            .device
            .create_shader_module(wgpu::ShaderModuleDescriptor {
                label: Some("projection-adam"),
                source: wgpu::ShaderSource::Wgsl(include_str!("../adam.wgsl").into()),
            });
        let projection = self
            .device
            .create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some("projection-adam"),
                layout: None,
                module: &module,
                entry_point: Some("adam_projection"),
                compilation_options: Default::default(),
                cache: None,
            });
        let layout = projection.get_bind_group_layout(0);
        let bindings = std::array::from_fn(|i| {
            self.proj[i].aw.projection_bind(
                &layout,
                self.block.dw_out(i).unwrap(),
                &self.proj[i].s_buf,
            )
        });
        TrainingWindow {
            projection,
            bindings,
            trainer: self,
            graph,
            small,
            free,
            busy: VecDeque::with_capacity(depth),
            dirty: false,
        }
    }
}
impl TrainingWindow<'_, '_> {
    pub fn pending(&self) -> usize {
        self.busy.len()
    }
    /// Returns false without advancing Adam or writing inputs if full.
    pub fn try_submit(&mut self, x: &[f32], target: &[f32]) -> bool {
        if self.free.is_empty() {
            return false;
        }
        let tr = &mut *self.trainer;
        let n = tr.cfg.tokens * tr.cfg.d_model;
        assert_eq!(x.len(), n);
        assert_eq!(target.len(), n);
        let slot = self.free.pop_front().unwrap();
        tr.sync_lr();
        let mut enc = tr.device.create_command_encoder(&Default::default());
        let weights = tr.proj.each_ref().map(|p| (p.aw.w_buffer(), &p.s_buf));
        self.graph
            .encode(&tr.block, &mut enc, weights, x, target, &slot.stage);
        {
            let mut pass = enc.begin_compute_pass(&Default::default());
            pass.set_pipeline(&self.projection);
            for (p, bind) in tr.proj.iter_mut().zip(&self.bindings) {
                p.aw.encode_projection(&mut pass, bind);
            }
        }
        // Consume the old scales in all dlat updates before replacing them.
        Small::encode(&self.small, tr, &mut enc);
        let tx = slot.tx.clone();
        enc.map_buffer_on_submit(&slot.stage, wgpu::MapMode::Read, .., move |r| {
            let _ = tx.send(r);
        });
        let index = tr.queue.submit([enc.finish()]);
        self.busy.push_back((slot, index));
        tr.steps += 1;
        self.dirty = true;
        true
    }
    /// Poll once. None means empty or the oldest callback has not fired.
    pub fn try_read(&mut self) -> Option<f32> {
        self.read(false)
    }
    pub fn wait_read(&mut self) -> f32 {
        self.read(true).expect("empty training window")
    }
    fn read(&mut self, wait: bool) -> Option<f32> {
        let (slot, id) = self.busy.front()?;
        let ready = match slot.rx.try_recv() {
            Ok(r) => r,
            Err(TryRecvError::Empty) => {
                self.trainer
                    .device
                    .poll(if wait {
                        wgpu::PollType::Wait {
                            submission_index: Some(id.clone()),
                            timeout: None,
                        }
                    } else {
                        wgpu::PollType::Poll
                    })
                    .expect("loss poll");
                if wait {
                    slot.rx.recv().expect("loss callback")
                } else {
                    match slot.rx.try_recv() {
                        Ok(r) => r,
                        Err(TryRecvError::Empty) => return None,
                        Err(_) => panic!("loss callback disconnected"),
                    }
                }
            }
            Err(_) => panic!("loss callback disconnected"),
        };
        ready.expect("loss map");
        let view = slot.stage.slice(..).get_mapped_range().expect("loss view");
        let loss = f32::from_le_bytes(view[..4].try_into().unwrap());
        drop(view);
        slot.stage.unmap();
        self.free.push_back(self.busy.pop_front().unwrap().0);
        Some(loss)
    }
    /// Discard unread losses. The checkpoint follows all submitted updates.
    pub fn finish(self) {
        drop(self);
    }
}
impl Drop for TrainingWindow<'_, '_> {
    fn drop(&mut self) {
        if self.dirty {
            Small::sync(&self.small, self.trainer);
        }
    }
}
