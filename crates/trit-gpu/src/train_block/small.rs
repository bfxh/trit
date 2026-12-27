//! While a window holds the trainer exclusively, scale and LN parameters and
//! their optimizer moments live on the device. One checkpoint on close restores
//! the host reference path, including its bias-correction step.
use super::{HostAdam, Trainer};
use crate::{adam_dev::adam_params, block::training::Training};
use wgpu::{Buffer, BufferUsages as U, CommandEncoder};

pub(super) struct Small {
    pub(super) w: Buffer,
    pub(super) m: Buffer,
    pub(super) v: Buffer,
    uniform: Buffer,
    bind: wgpu::BindGroup,
}
impl Small {
    pub(super) fn new(tr: &Trainer<'_>, graph: &Training) -> Vec<Self> {
        let make = |w: &Buffer, grad: &Buffer, values: &[f32], a: &HostAdam| {
            let buffer = |size, usage| {
                tr.device.create_buffer(&wgpu::BufferDescriptor {
                    label: Some("small-adam"),
                    size,
                    usage,
                    mapped_at_creation: false,
                })
            };
            let moment = |data: &[f32]| {
                let buf = buffer(w.size(), U::STORAGE | U::COPY_DST | U::COPY_SRC);
                tr.queue.write_buffer(&buf, 0, bytemuck::cast_slice(data));
                buf
            };
            let m = moment(a.read_m());
            let v = moment(a.read_v());
            tr.queue.write_buffer(w, 0, bytemuck::cast_slice(values));
            let uniform = buffer(
                std::mem::size_of::<crate::adam_dev::P>() as u64,
                U::UNIFORM | U::COPY_DST,
            );
            let entries: Vec<_> = [&uniform, w, grad, &m, &v]
                .into_iter()
                .enumerate()
                .map(|(i, b)| wgpu::BindGroupEntry {
                    binding: i as u32,
                    resource: b.as_entire_binding(),
                })
                .collect();
            let bind = tr.device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("small-adam"),
                layout: &tr.proj[0].aw.pipeline().get_bind_group_layout(0),
                entries: &entries,
            });
            Self {
                w: w.clone(),
                m,
                v,
                uniform,
                bind,
            }
        };
        let mut states = Vec::with_capacity(10);
        for (p, ds) in tr.proj.iter().zip(&graph.ds) {
            states.push(make(&p.s_buf, ds, &p.s, &p.as_));
        }
        let ln = [
            (&tr.gain1, &tr.a_g1),
            (&tr.bias1, &tr.a_b1),
            (&tr.gain2, &tr.a_g2),
            (&tr.bias2, &tr.a_b2),
        ];
        for ((w, g), (values, a)) in tr.block.ln_states().into_iter().zip(ln) {
            states.push(make(w, g, values, a));
        }
        states
    }
    pub(super) fn encode(states: &[Self], tr: &Trainer<'_>, enc: &mut CommandEncoder) {
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(tr.proj[0].aw.pipeline());
        for (i, s) in states.iter().enumerate() {
            let a = if i < 6 { &tr.proj[i].as_ } else { &tr.a_g1 };
            let n = (s.w.size() / 4) as u32;
            let p = adam_params(n, tr.steps + 1, a.lr, a.b1, a.b2, a.eps, a.wd);
            tr.queue.write_buffer(&s.uniform, 0, bytemuck::bytes_of(&p));
            pass.set_bind_group(0, &s.bind, &[]);
            pass.dispatch_workgroups(n.div_ceil(256), 1, 1);
        }
    }
    pub(super) fn sync(states: &[Self], tr: &mut Trainer<'_>) {
        let size = states.iter().map(|s| s.w.size() * 3).sum();
        let stage = tr.device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("adam-window-checkpoint"),
            size,
            usage: U::COPY_DST | U::MAP_READ,
            mapped_at_creation: false,
        });
        let mut enc = tr.device.create_command_encoder(&Default::default());
        let mut offset = 0;
        for s in states {
            for b in [&s.w, &s.m, &s.v] {
                enc.copy_buffer_to_buffer(b, 0, &stage, offset, b.size());
                offset += b.size();
            }
        }
        enc.map_buffer_on_submit(&stage, wgpu::MapMode::Read, .., |_| {});
        let index = tr.queue.submit([enc.finish()]);
        tr.device
            .poll(wgpu::PollType::Wait {
                submission_index: Some(index),
                timeout: None,
            })
            .expect("checkpoint poll");
        let view = stage.slice(..).get_mapped_range().expect("checkpoint map");
        let mut data = bytemuck::cast_slice::<u8, f32>(&view);
        let steps = tr.steps;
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
        drop(view);
        stage.unmap();
        tr.update_submission = None;
    }
}
