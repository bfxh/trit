//! 持久缓冲的 wgpu UI 管线：每帧一次实例化绘制，缓冲按三帧轮转复用。
use super::{Error, STRIDE, Stream, encode_into};
use crate::{Frame, Kind};

/// 同时留在队列里的帧数；也是实例/视口缓冲的环形槽数。
pub const FRAMES_IN_FLIGHT: usize = 3;
const INITIAL_CAPACITY: usize = 64;
const INSTANCE_BYTES: usize = STRIDE * 4;

/// 上一帧的提交统计。
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct RenderStats {
    /// 帧里的四边形总数。
    pub quads: u32,
    /// 经精确剔除后真正上传的实例数。
    pub drawn: u32,
    /// 当前实例缓冲容量（四边形数）。
    pub capacity: u32,
    /// 本帧使用的环形槽下标。
    pub slot: u8,
}

struct Slot {
    instances: wgpu::Buffer,
    viewport: wgpu::Buffer,
    bind_group: wgpu::BindGroup,
}

fn make_slot(device: &wgpu::Device, layout: &wgpu::BindGroupLayout, capacity: usize) -> Slot {
    use wgpu::*;
    let instances = device.create_buffer(&BufferDescriptor {
        label: Some("trit-ui instances"),
        size: (capacity * INSTANCE_BYTES) as u64,
        usage: BufferUsages::VERTEX | BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let viewport = device.create_buffer(&BufferDescriptor {
        label: Some("trit-ui viewport"),
        size: 4,
        usage: BufferUsages::UNIFORM | BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let bind_group = device.create_bind_group(&BindGroupDescriptor {
        label: Some("trit-ui"),
        layout,
        entries: &[BindGroupEntry {
            binding: 0,
            resource: viewport.as_entire_binding(),
        }],
    });
    Slot {
        instances,
        viewport,
        bind_group,
    }
}

fn visible(frame: &Frame, quad: &crate::Quad) -> bool {
    if quad.color[3] == 0 {
        return false;
    }
    if quad.kind == Kind::Glyph && quad.mask & 0x7fff == 0 {
        return false;
    }
    !frame
        .viewport()
        .intersect(quad.clip)
        .intersect(quad.bounds)
        .empty()
}

/// 可复用的 wgpu 管线。透明清屏，单采样、线性 RGBA8 目标、预乘 alpha 混合。
///
/// 实例、视口 uniform 和绑定组只在首次或扩容时创建；后续帧通过
/// `queue.write_buffer` 写入当前环形槽，整帧一次 `draw(0..6, 0..drawn)`。
pub struct Renderer {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pipeline: wgpu::RenderPipeline,
    layout: wgpu::BindGroupLayout,
    slots: [Slot; FRAMES_IN_FLIGHT],
    cursor: usize,
    capacity: usize,
    stream: Stream,
    bytes: Vec<u8>,
    stats: RenderStats,
}

impl Renderer {
    /// 创建管线，目标格式必须支持预乘 alpha 混合。
    pub fn new(device: &wgpu::Device, queue: &wgpu::Queue, format: wgpu::TextureFormat) -> Self {
        use wgpu::*;
        let shader = device.create_shader_module(ShaderModuleDescriptor {
            label: Some("trit-ui"),
            source: ShaderSource::Wgsl(super::WGSL.into()),
        });
        let pipeline = device.create_render_pipeline(&RenderPipelineDescriptor {
            label: Some("trit-ui"),
            layout: None,
            vertex: VertexState {
                module: &shader,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[Some(VertexBufferLayout {
                    array_stride: INSTANCE_BYTES as u64,
                    step_mode: VertexStepMode::Instance,
                    attributes: &vertex_attr_array![0 => Uint32x4, 1 => Uint32x3],
                })],
            },
            primitive: Default::default(),
            depth_stencil: None,
            multisample: Default::default(),
            fragment: Some(FragmentState {
                module: &shader,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(ColorTargetState {
                    format,
                    blend: Some(BlendState::PREMULTIPLIED_ALPHA_BLENDING),
                    write_mask: ColorWrites::ALL,
                })],
            }),
            multiview_mask: None,
            cache: None,
        });
        let layout = pipeline.get_bind_group_layout(0);
        let slots = std::array::from_fn(|_| make_slot(device, &layout, INITIAL_CAPACITY));
        Self {
            device: device.clone(),
            queue: queue.clone(),
            pipeline,
            layout,
            slots,
            cursor: 0,
            capacity: INITIAL_CAPACITY,
            stream: Stream {
                viewport: 0,
                words: Vec::with_capacity(INITIAL_CAPACITY * STRIDE),
            },
            bytes: Vec::with_capacity(INITIAL_CAPACITY * INSTANCE_BYTES),
            stats: RenderStats::default(),
        }
    }

    /// 上一帧统计。
    pub fn stats(&self) -> RenderStats {
        self.stats
    }

    fn grow(&mut self, needed: usize) -> Result<(), Error> {
        if needed <= self.capacity {
            return Ok(());
        }
        let limit = self.device.limits().max_buffer_size;
        let mut capacity = self.capacity.max(INITIAL_CAPACITY);
        while capacity < needed {
            capacity = capacity.checked_mul(2).ok_or(Error::DeviceLimit)?;
        }
        if u64::try_from(capacity)
            .ok()
            .and_then(|n| n.checked_mul(INSTANCE_BYTES as u64))
            .is_none_or(|bytes| bytes > limit)
        {
            let exact = u64::try_from(needed)
                .ok()
                .and_then(|n| n.checked_mul(INSTANCE_BYTES as u64))
                .ok_or(Error::DeviceLimit)?;
            if exact > limit {
                return Err(Error::DeviceLimit);
            }
            capacity = needed;
        }
        let slots = std::array::from_fn(|_| make_slot(&self.device, &self.layout, capacity));
        self.slots = slots;
        self.capacity = capacity;
        Ok(())
    }

    /// 编码并绘制一帧。调用者提供同尺寸 render pass，空视口或空列表不发出 draw。
    ///
    /// 整帧仍先经过 [`encode_into`] 校验；仅跳过 alpha 为零、字形掩码为零或
    /// 与视口/裁剪无交的四边形，因此像素输出与不剔除时一致。
    pub fn draw(&mut self, frame: &Frame, pass: &mut wgpu::RenderPass<'_>) -> Result<(), Error> {
        let total = u32::try_from(frame.quads.len()).map_err(|_| Error::DeviceLimit)?;
        if u64::from(total) * INSTANCE_BYTES as u64 > self.device.limits().max_buffer_size {
            return Err(Error::DeviceLimit);
        }
        encode_into(frame, &mut self.stream)?;
        if total == 0 || frame.viewport().empty() {
            self.stats = RenderStats {
                quads: total,
                drawn: 0,
                capacity: self.capacity as u32,
                slot: self.cursor as u8,
            };
            return Ok(());
        }
        self.bytes.clear();
        let mut drawn = 0usize;
        for (quad, words) in frame
            .quads
            .iter()
            .zip(self.stream.words.as_chunks::<STRIDE>().0)
        {
            if !visible(frame, quad) {
                continue;
            }
            drawn += 1;
            for word in words {
                self.bytes.extend_from_slice(&word.to_le_bytes());
            }
        }
        if drawn == 0 {
            self.stats = RenderStats {
                quads: total,
                drawn: 0,
                capacity: self.capacity as u32,
                slot: self.cursor as u8,
            };
            return Ok(());
        }
        self.grow(drawn)?;
        let slot_index = self.cursor;
        self.cursor = (self.cursor + 1) % FRAMES_IN_FLIGHT;
        let slot = &self.slots[slot_index];
        let count = u32::try_from(drawn).map_err(|_| Error::DeviceLimit)?;
        self.queue
            .write_buffer(&slot.instances, 0, &self.bytes[..drawn * INSTANCE_BYTES]);
        self.queue
            .write_buffer(&slot.viewport, 0, &self.stream.viewport.to_le_bytes());
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &slot.bind_group, &[]);
        pass.set_vertex_buffer(0, slot.instances.slice(..));
        pass.draw(0..6, 0..count);
        self.stats = RenderStats {
            quads: total,
            drawn: count,
            capacity: self.capacity as u32,
            slot: slot_index as u8,
        };
        Ok(())
    }
}
