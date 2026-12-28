//! Belnap FOUR 融合内核：一次 dispatch 产出 Equiv / Xor / Consensus 三路结果。
//! 与 `MultiValueGpu` 的逐运算路径共用双轨打包/解包与参考实现，便于交替 A/B 对拍。

use crate::device_id::{self, OpenedGpu};
use crate::multivalue::{B4Op, ValueMode, pack_b4, reference_b4, unpack_b4};
use trit_belnap::B4;
use wgpu::util::DeviceExt;

/// 一对输入的融合输出；`xor` 由 Equiv 双轨交换得到。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FusedB4Outputs {
    pub equiv: Vec<B4>,
    pub xor: Vec<B4>,
    pub consensus: Vec<B4>,
}

/// 独立融合执行器：一次 submit + 一次四轨回读。
pub struct B4FusedGpu {
    device: wgpu::Device,
    queue: wgpu::Queue,
    layout: wgpu::BindGroupLayout,
    pipeline: wgpu::ComputePipeline,
}

impl B4FusedGpu {
    /// 用规范索引 0（独显优先）打开设备；无可用 GPU 返回 `None`。
    pub fn new() -> Option<Self> {
        let opened = device_id::open(0, wgpu::Features::empty()).ok()?;
        Some(Self::from_opened(opened))
    }

    pub fn from_opened(opened: OpenedGpu) -> Self {
        Self::from_device(opened.device, opened.queue)
    }

    pub fn from_device(device: wgpu::Device, queue: wgpu::Queue) -> Self {
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("b4_fused"),
            source: wgpu::ShaderSource::Wgsl(include_str!("../b4_fused.wgsl").into()),
        });
        let entry = |binding, read_only| wgpu::BindGroupLayoutEntry {
            binding,
            visibility: wgpu::ShaderStages::COMPUTE,
            ty: wgpu::BindingType::Buffer {
                ty: if read_only {
                    wgpu::BufferBindingType::Storage { read_only: true }
                } else {
                    wgpu::BufferBindingType::Uniform
                },
                has_dynamic_offset: false,
                min_binding_size: None,
            },
            count: None,
        };
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("b4-fused-layout"),
            entries: &[
                entry(0, true),
                entry(1, true),
                entry(2, true),
                entry(3, true),
                wgpu::BindGroupLayoutEntry {
                    binding: 4,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Storage { read_only: false },
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 5,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform,
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                },
            ],
        });
        let pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("b4-fused-pl"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("b4-fused"),
            layout: Some(&pl),
            module: &module,
            entry_point: Some("b4_fused"),
            compilation_options: Default::default(),
            cache: None,
        });
        Self {
            device,
            queue,
            layout,
            pipeline,
        }
    }

    fn upload(&self, words: &[u32]) -> wgpu::Buffer {
        let data = if words.is_empty() { &[0u32][..] } else { words };
        self.device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::cast_slice(data),
                usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            })
    }

    /// 一次 dispatch 同时计算三种运算；三路输出长度都等于 `a.len()`。
    pub fn apply(&self, mode: ValueMode, a: &[B4], b: &[B4]) -> Result<FusedB4Outputs, String> {
        if a.len() != b.len() {
            return Err(format!(
                "融合内核要求 a/b 等长：a={}, b={}",
                a.len(),
                b.len()
            ));
        }
        if a.is_empty() {
            return Ok(FusedB4Outputs {
                equiv: Vec::new(),
                xor: Vec::new(),
                consensus: Vec::new(),
            });
        }
        let (a_t, a_f) = pack_b4(a);
        let (b_t, b_f) = pack_b4(b);
        let words = a_t.len();
        let total = words * 4;
        let at = self.upload(&a_t);
        let af = self.upload(&a_f);
        let bt = self.upload(&b_t);
        let bf = self.upload(&b_f);
        let out = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("b4-fused-out"),
            size: (total * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        let params = self
            .device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("b4-fused-params"),
                contents: bytemuck::cast_slice(&[words as u32, mode.code(), 0, 0]),
                usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            });
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("b4-fused-bg"),
            layout: &self.layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: at.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: af.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: bt.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: bf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: out.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("b4-fused"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.pipeline);
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(words.div_ceil(64) as u32, 1, 1);
        }
        self.queue.submit(Some(enc.finish()));
        let bytes = (total * 4) as u64;
        let staging = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("b4-fused-readback"),
            size: bytes,
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(&out, 0, &staging, 0, bytes);
        self.queue.submit(Some(enc.finish()));
        let slice = staging.slice(0..bytes);
        let (tx, rx) = std::sync::mpsc::channel();
        slice.map_async(wgpu::MapMode::Read, move |result| {
            let _ = tx.send(result);
        });
        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());
        let _ = rx.recv();
        let words_out = {
            let data = slice.get_mapped_range().expect("b4 fused readback");
            bytemuck::cast_slice::<u8, u32>(&data).to_vec()
        };
        staging.unmap();
        let (eq_t, rest) = words_out.split_at(words);
        let (eq_f, rest) = rest.split_at(words);
        let (co_t, co_f) = rest.split_at(words);
        Ok(FusedB4Outputs {
            equiv: unpack_b4(eq_t, eq_f, a.len()),
            xor: unpack_b4(eq_f, eq_t, a.len()),
            consensus: unpack_b4(co_t, co_f, a.len()),
        })
    }
}

/// CPU 参考三路输出：Equiv/Xor/Consensus 与逐运算参考完全同源。
pub fn reference_fused(mode: ValueMode, a: &[B4], b: &[B4]) -> Result<FusedB4Outputs, String> {
    if a.len() != b.len() {
        return Err(format!(
            "融合内核要求 a/b 等长：a={}, b={}",
            a.len(),
            b.len()
        ));
    }
    Ok(FusedB4Outputs {
        equiv: a
            .iter()
            .zip(b)
            .map(|(&x, &y)| reference_b4(B4Op::Equiv, mode, x, y))
            .collect(),
        xor: a
            .iter()
            .zip(b)
            .map(|(&x, &y)| reference_b4(B4Op::Xor, mode, x, y))
            .collect(),
        consensus: a
            .iter()
            .zip(b)
            .map(|(&x, &y)| reference_b4(B4Op::Consensus, mode, x, y))
            .collect(),
    })
}
