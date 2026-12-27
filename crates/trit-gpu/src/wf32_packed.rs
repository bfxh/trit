//! WF32 的 2-bit 打包与稀疏索引内核路径（新增，不改现有双导轨内核）。
//!
//! - [`pack_2bit_rows`]：把三值矩阵按行打成 2-bit 码（`0=0, 1=+1, 2=-1`，16 trit/u32）；
//! - [`build_sparse_index`]：压缩每行非零项成 CSR 索引表（`idx = k<<1 | sign`）；
//! - [`PackedPlan`]：持有两套内核（`Packed8` 与 `SparseList`）的缓冲和管线：
//!   * `Packed8` 每线程算 8 列、整字全零直接跳过、激活按行主序 `[k][n]` 用 `vec4` 连续装载；
//!   * `SparseList` 只遍历非零索引，激活用与 WF32 一致的列主序 `[n][kpad]`。
//!
//! 两个内核都与标量参考逐元素对拍；正确性测试见 `tests/wf32_packed.rs`。

use crate::matmul_wf32::Wf32Gpu;

pub const PACKED_WORKGROUP: u32 = 64;

/// 2-bit 打包后每行需要多少个 `u32`（每字 16 个 trit）。
pub fn words16(k: usize) -> usize {
    k.div_ceil(16)
}

/// 三值矩阵（m×k 行主序）→ 2-bit 打包行（m × words16）。
pub fn pack_2bit_rows(values: &[i32], k: usize) -> Vec<u32> {
    assert!(
        k > 0 && values.len().is_multiple_of(k),
        "values 长度必须是 k 的整数倍"
    );
    let w16 = words16(k);
    let rows = values.len() / k;
    let mut out = vec![0u32; rows * w16];
    for (row, chunk) in values.chunks(k).enumerate() {
        for (col, &v) in chunk.iter().enumerate() {
            let code = match v {
                1 => 1u32,
                -1 => 2u32,
                _ => 0,
            };
            if code != 0 {
                out[row * w16 + col / 16] |= code << (2 * (col % 16));
            }
        }
    }
    out
}

/// 三值矩阵（m×k 行主序）→ CSR 非零索引表 `(idx, row_ptr)`。
///
/// `idx[i] = (k_index << 1) | sign_bit`，`sign_bit = 1` 表示 `+1`，`0` 表示 `-1`。
pub fn build_sparse_index(values: &[i32], k: usize) -> (Vec<u32>, Vec<u32>) {
    assert!(
        k > 0 && values.len().is_multiple_of(k),
        "values 长度必须是 k 的整数倍"
    );
    let rows = values.len() / k;
    let mut idx = Vec::new();
    let mut row_ptr = Vec::with_capacity(rows + 1);
    row_ptr.push(0u32);
    for row in 0..rows {
        for col in 0..k {
            let v = values[row * k + col];
            if v != 0 {
                let sign = u32::from(v > 0);
                idx.push(((col as u32) << 1) | sign);
            }
        }
        row_ptr.push(idx.len() as u32);
    }
    (idx, row_ptr)
}

/// 两种打包内核。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PackedKernel {
    /// 2-bit 直接解码 + 8 列 vec4 装载 + 全零字跳过（激活行主序 `[k][n]`）。
    Packed8,
    /// 只遍历非零索引的稀疏路径（激活列主序 `[n][kpad]`）。
    SparseList,
}

fn storage_entry(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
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

/// 打包三值内核的常驻计划：缓冲按 `(m, n, k)` 分配一次，之后换权重/激活复用。
pub struct PackedPlan<'g> {
    gpu: &'g Wf32Gpu,
    m: usize,
    n: usize,
    k: usize,
    words: usize,
    words16: usize,
    pipeline8: wgpu::ComputePipeline,
    pipeline_sparse: wgpu::ComputePipeline,
    bind8: wgpu::BindGroup,
    bind_sparse: wgpu::BindGroup,
    a_packed: wgpu::Buffer,
    b_row: wgpu::Buffer,
    b_col: wgpu::Buffer,
    out: wgpu::Buffer,
    staging: wgpu::Buffer,
    idx: wgpu::Buffer,
    row_ptr: wgpu::Buffer,
}

impl<'g> PackedPlan<'g> {
    /// 每个打包行占用的 u32 字数（16 个 trit 一字）。
    pub fn words16(&self) -> usize {
        self.words16
    }

    /// 建缓冲与管线。所有缓冲先清零，权重/激活由 `set_*` 灌入。
    pub fn new(gpu: &'g Wf32Gpu, m: usize, n: usize, k: usize) -> Self {
        assert!(m > 0 && n > 0 && k > 0, "PackedPlan 维度必须 > 0");
        let words = k.div_ceil(32);
        let w16 = words16(k);
        let kpad = words * 32;
        let device = &gpu.device;
        let queue = &gpu.queue;

        let zeroed = |label: &str, size: u64, usage: wgpu::BufferUsages| {
            let size = size.max(4);
            let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size,
                usage,
                mapped_at_creation: false,
            });
            queue.write_buffer(&buffer, 0, &vec![0u8; size as usize]);
            buffer
        };
        let usage = wgpu::BufferUsages::STORAGE
            | wgpu::BufferUsages::COPY_DST
            | wgpu::BufferUsages::COPY_SRC;
        let a_packed = zeroed("wf32p-a", (m * w16 * 4) as u64, usage);
        let b_row = zeroed("wf32p-b-row", (k * n * 4) as u64, usage);
        let b_col = zeroed("wf32p-b-col", (n * kpad * 4) as u64, usage);
        let out = zeroed("wf32p-out", (m * n * 4) as u64, usage);
        let staging = zeroed(
            "wf32p-staging",
            (m * n * 4) as u64,
            wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
        );
        let idx = zeroed("wf32p-idx", (m * k * 4) as u64, usage);
        let row_ptr = zeroed("wf32p-rowptr", ((m + 1) * 4) as u64, usage);
        let params = zeroed(
            "wf32p-params",
            32,
            wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        );
        let values: [u32; 8] = [
            m as u32,
            n as u32,
            k as u32,
            words as u32,
            w16 as u32,
            0,
            0,
            0,
        ];
        queue.write_buffer(&params, 0, bytemuck::cast_slice(&values));

        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("wf32-packed"),
            entries: &[
                storage_entry(0, true),
                storage_entry(1, true),
                storage_entry(2, false),
                wgpu::BindGroupLayoutEntry {
                    binding: 3,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform,
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                },
                storage_entry(4, true),
                storage_entry(5, true),
            ],
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None,
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("wf32-packed"),
            source: wgpu::ShaderSource::Wgsl(include_str!("wf32_packed.wgsl").into()),
        });
        let pipeline = |entry: &str| {
            device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(entry),
                layout: Some(&pipeline_layout),
                module: &shader,
                entry_point: Some(entry),
                compilation_options: Default::default(),
                cache: None,
            })
        };
        let pipeline8 = pipeline("packed8");
        let pipeline_sparse = pipeline("sparse_list");
        let bind = |b_act: &wgpu::Buffer| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("wf32-packed"),
                layout: &layout,
                entries: &[
                    wgpu::BindGroupEntry {
                        binding: 0,
                        resource: a_packed.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 1,
                        resource: b_act.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 2,
                        resource: out.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 3,
                        resource: params.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 4,
                        resource: idx.as_entire_binding(),
                    },
                    wgpu::BindGroupEntry {
                        binding: 5,
                        resource: row_ptr.as_entire_binding(),
                    },
                ],
            })
        };
        let bind8 = bind(&b_row);
        let bind_sparse = bind(&b_col);
        Self {
            gpu,
            m,
            n,
            k,
            words,
            words16: w16,
            pipeline8,
            pipeline_sparse,
            bind8,
            bind_sparse,
            a_packed,
            b_row,
            b_col,
            out,
            staging,
            idx,
            row_ptr,
        }
    }

    pub fn shape(&self) -> (usize, usize, usize) {
        (self.m, self.n, self.k)
    }

    /// 上传三值权重（m×k 行主序 `-1/0/1`）：同时写入 2-bit 打包和稀疏索引表。
    pub fn set_weights(&self, a: &[i32]) {
        assert_eq!(a.len(), self.m * self.k, "权重长度必须是 m*k");
        let packed = pack_2bit_rows(a, self.k);
        let (idx, row_ptr) = build_sparse_index(a, self.k);
        let q = &self.gpu.queue;
        q.write_buffer(&self.a_packed, 0, bytemuck::cast_slice(&packed));
        q.write_buffer(&self.idx, 0, bytemuck::cast_slice(&idx));
        q.write_buffer(&self.row_ptr, 0, bytemuck::cast_slice(&row_ptr));
    }

    /// 上传行主序激活 `b_row[k][n]`（给 `Packed8` 用）。
    pub fn set_b_row(&self, b: &[f32]) {
        assert_eq!(b.len(), self.k * self.n, "b_row 长度必须是 k*n");
        self.gpu
            .queue
            .write_buffer(&self.b_row, 0, bytemuck::cast_slice(b));
    }

    /// 上传列主序激活 `b_col[n][kpad]`（给 `SparseList` 用，与 WF32 布局一致）。
    pub fn set_b_col(&self, b: &[f32]) {
        assert_eq!(
            b.len(),
            self.n * self.words * 32,
            "b_col 长度必须是 n*words*32"
        );
        self.gpu
            .queue
            .write_buffer(&self.b_col, 0, bytemuck::cast_slice(b));
    }

    pub fn grid(&self, kernel: PackedKernel) -> (u32, u32, u32) {
        match kernel {
            PackedKernel::Packed8 => {
                let cols8 = self.n.div_ceil(8) as u32;
                let threads = self.m as u32 * cols8;
                (threads.div_ceil(PACKED_WORKGROUP), 1, 1)
            }
            PackedKernel::SparseList => {
                (((self.m * self.n) as u32).div_ceil(PACKED_WORKGROUP), 1, 1)
            }
        }
    }

    /// 把一次 compute 派发写进 encoder。
    pub fn encode(&self, encoder: &mut wgpu::CommandEncoder, kernel: PackedKernel) {
        let (pipeline, bind) = match kernel {
            PackedKernel::Packed8 => (&self.pipeline8, &self.bind8),
            PackedKernel::SparseList => (&self.pipeline_sparse, &self.bind_sparse),
        };
        let grid = self.grid(kernel);
        let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(pipeline);
        pass.set_bind_group(0, bind, &[]);
        pass.dispatch_workgroups(grid.0, grid.1, grid.2);
    }

    /// 读回内部 `out` 到主机（`[m][n]` 行主序）。
    pub fn read_back(&self) -> Vec<f32> {
        let bytes = (self.m * self.n * 4) as u64;
        let mut encoder = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        encoder.copy_buffer_to_buffer(&self.out, 0, &self.staging, 0, bytes);
        self.gpu.queue.submit([encoder.finish()]);
        self.staging
            .slice(..)
            .map_async(wgpu::MapMode::Read, |_| {});
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll packed map");
        let data = {
            let view = self
                .staging
                .slice(..)
                .get_mapped_range()
                .expect("packed map");
            view.to_vec()
        };
        self.staging.unmap();
        data.as_chunks::<4>()
            .0
            .iter()
            .map(|c| f32::from_le_bytes(*c))
            .collect()
    }

    /// 执行一次打包内核并读回 `[m][n]` 结果。
    pub fn run(&self, kernel: PackedKernel) -> Vec<f32> {
        let mut encoder = self
            .gpu
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        self.encode(&mut encoder, kernel);
        self.gpu.queue.submit([encoder.finish()]);
        self.read_back()
    }
}
