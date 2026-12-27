//! LayerNorm + WF32 投影激活打包融合（`ln_proj.wgsl::ln_pack_fwd`；flags 未置位时只写激活列）。
use crate::matmul_wf32::Wf32Gpu;
mod shared;
const EPS: f32 = 1e-5;
#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Params {
    rows: u32,
    d: u32,
    kpad: u32,
    pad0: u32,
    eps: f32,
    pad1: f32,
    pad2: f32,
    pad3: f32,
}
fn storage(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Storage { read_only },
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}
/// 融合的 LayerNorm + 投影输入打包计划。
pub struct LnProjPack<'g> {
    gpu: &'g Wf32Gpu,
    rows: usize,
    d: usize,
    kpad: usize,
    pipeline: wgpu::ComputePipeline,
    bind: wgpu::BindGroup,
    bind_min: wgpu::BindGroup,
    x: wgpu::Buffer,
    gain: wgpu::Buffer,
    bias: wgpu::Buffer,
    _xh: wgpu::Buffer,
    _rstd: wgpu::Buffer,
    y: wgpu::Buffer,
    bcol: wgpu::Buffer,
    staging: wgpu::Buffer,
}

impl<'g> LnProjPack<'g> {
    pub fn new(gpu: &'g Wf32Gpu, rows: usize, d: usize) -> Self {
        Self::assemble(gpu, rows, d, None)
    }

    pub fn kpad(&self) -> usize {
        self.kpad
    }

    /// 上传 `x[rows][d]`、`gain[d]`、`bias[d]`。
    pub fn upload(&self, x: &[f32], gain: &[f32], bias: &[f32]) {
        assert_eq!(x.len(), self.rows * self.d, "x 长度");
        assert_eq!(gain.len(), self.d, "gain 长度");
        assert_eq!(bias.len(), self.d, "bias 长度");
        let q = &self.gpu.queue;
        q.write_buffer(&self.x, 0, bytemuck::cast_slice(x));
        q.write_buffer(&self.gain, 0, bytemuck::cast_slice(gain));
        q.write_buffer(&self.bias, 0, bytemuck::cast_slice(bias));
    }

    /// 把融合派发写进 encoder（一行一个 workgroup）；`aux` 为 false 时只写投影激活列。
    pub(crate) fn encode_aux(&self, encoder: &mut wgpu::CommandEncoder, aux: bool) {
        let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        self.encode_aux_in(&mut pass, aux);
    }

    pub(crate) fn encode_aux_in(&self, pass: &mut wgpu::ComputePass<'_>, aux: bool) {
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, if aux { &self.bind } else { &self.bind_min }, &[]);
        pass.dispatch_workgroups(self.rows as u32, 1, 1);
    }

    /// 写全部中间量（`y/xh/rstd` 与投影激活列）。
    pub fn encode(&self, encoder: &mut wgpu::CommandEncoder) {
        self.encode_aux(encoder, true);
    }

    /// 执行并读回 `(y[rows][d], b_col[rows][kpad])`。
    pub fn run(&self) -> (Vec<f32>, Vec<f32>) {
        let mut encoder = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut encoder);
        let y_bytes = (self.rows * self.d * 4) as u64;
        let b_bytes = (self.rows * self.kpad * 4) as u64;
        encoder.copy_buffer_to_buffer(&self.y, 0, &self.staging, 0, y_bytes);
        encoder.copy_buffer_to_buffer(&self.bcol, 0, &self.staging, y_bytes, b_bytes);
        self.gpu.queue.submit([encoder.finish()]);
        self.staging
            .slice(..)
            .map_async(wgpu::MapMode::Read, |_| {});
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll ln_proj");
        let data = {
            let view = self
                .staging
                .slice(..)
                .get_mapped_range()
                .expect("map ln_proj");
            view.to_vec()
        };
        self.staging.unmap();
        let all: Vec<f32> = data
            .as_chunks::<4>()
            .0
            .iter()
            .map(|c| f32::from_le_bytes(*c))
            .collect();
        (
            all[..self.rows * self.d].to_vec(),
            all[self.rows * self.d..].to_vec(),
        )
    }
}
