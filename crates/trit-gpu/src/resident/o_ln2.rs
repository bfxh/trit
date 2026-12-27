//! O 投影融合 epilogue（复用 resident_epilogue.wgsl mode=2）+ token-major LN2：
//! O GEMM 直接写出 scaled O + 残差（token-major xv）到 ln2.x，LN2 只做连续读取归一化。

use super::ln2::FusedLn2;
use crate::bench::{storage, storage_with, uniform};
use crate::block::Block;
use crate::matmul_wf32_plan::Wf32Plan;
use wgpu::util::DeviceExt;
use wgpu::{BindGroup, Buffer, ComputePass, ComputePipeline};
pub(super) struct OLn2 {
    proj: OProj,
    ln2: Ln2Tok,
}
struct OProj {
    pipe: ComputePipeline,
    bind: BindGroup,
    grid: (u32, u32, u32),
}

pub(super) struct Ln2Tok {
    pipe: ComputePipeline,
    bind: BindGroup,
    rows: u32,
}
impl OLn2 {
    pub(super) fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let proj = OProj::new(b, scales)?;
        let ln2 = Ln2Tok::new(b)?;
        Some(Self { proj, ln2 })
    }
    fn encode_in(&self, pass: &mut ComputePass<'_>) {
        self.proj.encode_in(pass);
        self.ln2.encode_in(pass);
    }
}
impl OProj {
    fn new(b: &Block<'_>, scales: &[Buffer]) -> Option<Self> {
        let plan = &b.proj[3].fwd;
        let (m, n, k) = plan.shape();
        let d = b.cfg.d_model;
        if m != d || k != d || !d.is_multiple_of(4) {
            return None;
        }
        let dev = b.gpu.device();
        let layout = dev.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("o-epi"),
            entries: &[
                storage(0),
                storage(1),
                storage(2),
                storage_with(3, false),
                uniform(4),
                storage(5),
                storage(6),
            ],
        });
        let pipe_layout = dev.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("o-epi"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("o-epi"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_epilogue.wgsl").into()),
        });
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("o-epi"),
            layout: Some(&pipe_layout),
            module: &shader,
            entry_point: Some("main_epi"),
            compilation_options: Default::default(),
            cache: None,
        });
        let params = [
            m as u32,
            n as u32,
            k as u32,
            k.div_ceil(32) as u32,
            2,
            d as u32,
            0,
            0,
        ];
        let prm = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("o-epi-params"),
            contents: bytemuck::cast_slice(&params),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let (ap, an) = plan.weight_buffers();
        let bufs: [&Buffer; 7] = [
            ap,
            an,
            plan.b_buffer(),
            &b.ln2.x,
            &prm,
            &scales[3],
            &b.ln1.x,
        ];
        let entries: [_; 7] = std::array::from_fn(|i| wgpu::BindGroupEntry {
            binding: i as u32,
            resource: bufs[i].as_entire_binding(),
        });
        let bind = dev.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("o-epi"),
            layout: &layout,
            entries: &entries,
        });
        Some(Self {
            pipe,
            bind,
            grid: ((n as u32).div_ceil(32), (m as u32).div_ceil(64), 1),
        })
    }
    fn encode_in(&self, pass: &mut ComputePass<'_>) {
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.grid.0, self.grid.1, self.grid.2);
    }
}
pub(super) fn ln2_tok_supported(d: usize) -> bool {
    d <= 1024 && d.is_multiple_of(4)
}
impl Ln2Tok {
    fn new(b: &Block<'_>) -> Option<Self> {
        let (rows, d) = (b.cfg.tokens, b.cfg.d_model);
        if !ln2_tok_supported(d) {
            return None;
        }
        let dev = b.gpu.device();
        let shader = dev.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("resident-ln2-tok"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../resident_ln2_tok.wgsl").into()),
        });
        let entry = "ln2_tok";
        let pipe = dev.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some(entry),
            layout: None,
            module: &shader,
            entry_point: Some(entry),
            compilation_options: Default::default(),
            cache: None,
        });
        let layout = pipe.get_bind_group_layout(0);
        let kpad = d.div_ceil(32) * 32;
        let params = dev.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("ln2-tok-p"),
            contents: bytemuck::cast_slice(&[
                rows as u32,
                d as u32,
                kpad as u32,
                0,
                f32::to_bits(1e-5),
                0,
                0,
                0,
            ]),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let bufs: [&Buffer; 5] = [
            &params,
            &b.ln2.x,
            &b.ln2.gain,
            &b.ln2.bias,
            b.proj[4].fwd.b_buffer(),
        ];
        let entries: [_; 5] = std::array::from_fn(|i| wgpu::BindGroupEntry {
            binding: i as u32,
            resource: bufs[i].as_entire_binding(),
        });
        let bind = dev.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some(entry),
            layout: &layout,
            entries: &entries,
        });
        Some(Self {
            pipe,
            bind,
            rows: rows as u32,
        })
    }
    fn encode_in(&self, pass: &mut ComputePass<'_>) {
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, &self.bind, &[]);
        pass.dispatch_workgroups(self.rows, 1, 1);
    }
}
impl super::Graph {
    pub(super) fn encode_o_ln2(
        &self,
        pass: &mut ComputePass<'_>,
        plan: &Wf32Plan<'_>,
        ln2: &FusedLn2,
    ) {
        if let Some(o) = &self.o_ln2 {
            o.encode_in(pass);
        } else {
            plan.encode_tiled64x32_in(pass, &self.gemm);
            ln2.encode_in(pass);
        }
    }
}
#[cfg(test)]
#[path = "o_ln2_tests.rs"]
mod tests;
