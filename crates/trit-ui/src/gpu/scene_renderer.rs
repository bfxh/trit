//! 带深度与方向光的 3D 网格管线：GPU 实例化、包围球剔除、三帧环形缓冲。
use std::num::NonZeroU64;
use wgpu::util::{BufferInitDescriptor, DeviceExt};

use super::SCENE_WGSL;
use crate::scene::{Camera, Instance, Mat4, Mesh, SceneError, sphere_visible, transform_point};

/// 3D 管线要求的深度附件格式；render pass 需按此格式清为 1.0。
pub const DEPTH_FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Depth32Float;

const FRAMES_IN_FLIGHT: usize = 3;
const INITIAL_CAPACITY: usize = 64;
const INSTANCE_BYTES: usize = 80;
const VERTEX_BYTES: usize = 24;
const UNIFORM_BYTES: usize = 80;
const DEFAULT_LIGHT: [f32; 4] = [0.408_248_3, 0.816_496_6, 0.408_248_3, 0.28];

const VERTEX_ATTRS: [wgpu::VertexAttribute; 2] =
    wgpu::vertex_attr_array![0 => Float32x3, 1 => Float32x3];
const INSTANCE_ATTRS: [wgpu::VertexAttribute; 5] = wgpu::vertex_attr_array![
    2 => Float32x4, 3 => Float32x4, 4 => Float32x4, 5 => Float32x4, 6 => Float32x4
];

/// 已上传到设备的三角网格，包围球用于视锥剔除。
pub struct GpuMesh {
    vertices: wgpu::Buffer,
    indices: wgpu::Buffer,
    index_count: u32,
    center: [f32; 3],
    radius: f32,
}

impl GpuMesh {
    /// 索引数。
    pub fn index_count(&self) -> u32 {
        self.index_count
    }

    /// 三角形数。
    pub fn triangle_count(&self) -> u32 {
        self.index_count / 3
    }

    /// 模型空间包围球中心。
    pub fn center(&self) -> [f32; 3] {
        self.center
    }

    /// 模型空间包围球半径。
    pub fn radius(&self) -> f32 {
        self.radius
    }
}

struct Slot {
    instances: wgpu::Buffer,
    uniform: wgpu::Buffer,
    bind_group: wgpu::BindGroup,
}

/// 一帧的场景提交统计。
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct SceneStats {
    /// 提交的实例总数。
    pub instances: u32,
    /// 通过视锥剔除并真正绘制的实例数。
    pub drawn: u32,
    /// 被剔除的实例数。
    pub culled: u32,
    /// 发出的 `draw_indexed` 次数（按网格分批）。
    pub draw_calls: u32,
    /// 绘制的三角形总数。
    pub triangles: u64,
    /// 当前实例缓冲容量。
    pub capacity: u32,
    /// 本帧使用的环形槽下标。
    pub slot: u8,
}

fn make_slot(device: &wgpu::Device, layout: &wgpu::BindGroupLayout, capacity: usize) -> Slot {
    let instances = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("trit-scene instances"),
        size: (capacity * INSTANCE_BYTES) as u64,
        usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let uniform = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("trit-scene camera"),
        size: UNIFORM_BYTES as u64,
        usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let bind_group = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("trit-scene"),
        layout,
        entries: &[wgpu::BindGroupEntry {
            binding: 0,
            resource: uniform.as_entire_binding(),
        }],
    });
    Slot {
        instances,
        uniform,
        bind_group,
    }
}

fn push_f32(out: &mut Vec<u8>, value: f32) {
    out.extend_from_slice(&value.to_le_bytes());
}

fn encode_uniform(view_proj: &Mat4, light: [f32; 4]) -> [u8; UNIFORM_BYTES] {
    let mut out = [0u8; UNIFORM_BYTES];
    let mut at = 0;
    for column in view_proj {
        for value in column {
            out[at..at + 4].copy_from_slice(&value.to_le_bytes());
            at += 4;
        }
    }
    for value in light {
        out[at..at + 4].copy_from_slice(&value.to_le_bytes());
        at += 4;
    }
    out
}

fn bounds_scale(model: &Mat4) -> f32 {
    let mut scale: f32 = 0.0;
    for column in &model[..3] {
        let len = (column[0] * column[0] + column[1] * column[1] + column[2] * column[2]).sqrt();
        scale = scale.max(len);
    }
    scale
}

/// 可复用的 wgpu 3D 网格管线。
///
/// render pass 必须带 `Depth32Float` 深度附件；管线清理由调用者负责。
/// 每帧校验实例、做视锥剔除、按网格计数排序后写实例缓冲，每个非空网格
/// 发出一次实例化 `draw_indexed`。近裁面裁剪和透视插值由 GPU 完成。
pub struct SceneRenderer {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pipeline: wgpu::RenderPipeline,
    layout: wgpu::BindGroupLayout,
    slots: [Slot; FRAMES_IN_FLIGHT],
    cursor: usize,
    capacity: usize,
    light: [f32; 4],
    bytes: Vec<u8>,
    visible: Vec<u32>,
    counts: Vec<u32>,
    offsets: Vec<u32>,
    write: Vec<u32>,
    order: Vec<u32>,
}

impl SceneRenderer {
    /// 创建管线；目标颜色格式与调用者的 render pass 一致。
    pub fn new(device: &wgpu::Device, queue: &wgpu::Queue, format: wgpu::TextureFormat) -> Self {
        let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("trit-scene"),
            source: wgpu::ShaderSource::Wgsl(SCENE_WGSL.into()),
        });
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("trit-scene"),
            entries: &[wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::VERTEX_FRAGMENT,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: NonZeroU64::new(UNIFORM_BYTES as u64),
                },
                count: None,
            }],
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("trit-scene"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("trit-scene"),
            layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &shader,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[
                    Some(wgpu::VertexBufferLayout {
                        array_stride: VERTEX_BYTES as u64,
                        step_mode: wgpu::VertexStepMode::Vertex,
                        attributes: &VERTEX_ATTRS,
                    }),
                    Some(wgpu::VertexBufferLayout {
                        array_stride: INSTANCE_BYTES as u64,
                        step_mode: wgpu::VertexStepMode::Instance,
                        attributes: &INSTANCE_ATTRS,
                    }),
                ],
            },
            primitive: wgpu::PrimitiveState {
                topology: wgpu::PrimitiveTopology::TriangleList,
                cull_mode: None,
                ..Default::default()
            },
            depth_stencil: Some(wgpu::DepthStencilState {
                format: DEPTH_FORMAT,
                depth_write_enabled: Some(true),
                depth_compare: Some(wgpu::CompareFunction::Less),
                stencil: wgpu::StencilState::default(),
                bias: wgpu::DepthBiasState::default(),
            }),
            multisample: wgpu::MultisampleState::default(),
            fragment: Some(wgpu::FragmentState {
                module: &shader,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState {
                    format,
                    blend: None,
                    write_mask: wgpu::ColorWrites::ALL,
                })],
            }),
            multiview_mask: None,
            cache: None,
        });
        let slots = std::array::from_fn(|_| make_slot(device, &layout, INITIAL_CAPACITY));
        Self {
            device: device.clone(),
            queue: queue.clone(),
            pipeline,
            layout,
            slots,
            cursor: 0,
            capacity: INITIAL_CAPACITY,
            light: DEFAULT_LIGHT,
            bytes: Vec::with_capacity(INITIAL_CAPACITY * INSTANCE_BYTES),
            visible: Vec::new(),
            counts: Vec::new(),
            offsets: Vec::new(),
            write: Vec::new(),
            order: Vec::new(),
        }
    }

    /// 上传一个已校验的网格；索引数超过 u32 或设备缓冲上限时返回错误。
    pub fn upload_mesh(&self, mesh: &Mesh) -> Result<GpuMesh, SceneError> {
        let index_count =
            u32::try_from(mesh.indices().len()).map_err(|_| SceneError::DeviceLimit)?;
        let mut vertices = Vec::with_capacity(mesh.vertices().len() * VERTEX_BYTES);
        for vertex in mesh.vertices() {
            for value in vertex.position.into_iter().chain(vertex.normal) {
                push_f32(&mut vertices, value);
            }
        }
        let mut indices = Vec::with_capacity(mesh.indices().len() * 4);
        for &index in mesh.indices() {
            indices.extend_from_slice(&index.to_le_bytes());
        }
        let limit = self.device.limits().max_buffer_size;
        if vertices.len() as u64 > limit || indices.len() as u64 > limit {
            return Err(SceneError::DeviceLimit);
        }
        let vertices = self.device.create_buffer_init(&BufferInitDescriptor {
            label: Some("trit-scene vertices"),
            contents: &vertices,
            usage: wgpu::BufferUsages::VERTEX,
        });
        let indices = self.device.create_buffer_init(&BufferInitDescriptor {
            label: Some("trit-scene indices"),
            contents: &indices,
            usage: wgpu::BufferUsages::INDEX,
        });
        Ok(GpuMesh {
            vertices,
            indices,
            index_count,
            center: mesh.center(),
            radius: mesh.radius(),
        })
    }

    /// 设置一条从场景指向光源的单位方向和环境光比例（0 到 1）。
    pub fn set_light(&mut self, direction: [f32; 3], ambient: f32) -> Result<(), SceneError> {
        if !direction.iter().all(|v| v.is_finite()) || !ambient.is_finite() {
            return Err(SceneError::InvalidLight("direction"));
        }
        let len = (direction[0] * direction[0]
            + direction[1] * direction[1]
            + direction[2] * direction[2])
            .sqrt();
        if !len.is_finite() || len < 1e-6 {
            return Err(SceneError::InvalidLight("direction"));
        }
        if !(0.0..=1.0).contains(&ambient) {
            return Err(SceneError::InvalidLight("ambient"));
        }
        self.light = [
            direction[0] / len,
            direction[1] / len,
            direction[2] / len,
            ambient,
        ];
        Ok(())
    }

    fn grow(&mut self, needed: usize) -> Result<(), SceneError> {
        if needed <= self.capacity {
            return Ok(());
        }
        let limit = self.device.limits().max_buffer_size;
        let mut capacity = self.capacity.max(INITIAL_CAPACITY);
        while capacity < needed {
            capacity = capacity.checked_mul(2).ok_or(SceneError::DeviceLimit)?;
        }
        if u64::try_from(capacity)
            .ok()
            .and_then(|n| n.checked_mul(INSTANCE_BYTES as u64))
            .is_none_or(|bytes| bytes > limit)
        {
            let exact = u64::try_from(needed)
                .ok()
                .and_then(|n| n.checked_mul(INSTANCE_BYTES as u64))
                .ok_or(SceneError::DeviceLimit)?;
            if exact > limit {
                return Err(SceneError::DeviceLimit);
            }
            capacity = needed;
        }
        let slots = std::array::from_fn(|_| make_slot(&self.device, &self.layout, capacity));
        self.slots = slots;
        self.capacity = capacity;
        Ok(())
    }

    /// 绘制一帧场景，返回提交统计。
    ///
    /// 先校验全部实例并做包围球视锥剔除，再按网格分桶写入当前环形槽；
    /// 被剔除的实例不占实例缓冲，也不产生绘制调用。
    pub fn draw(
        &mut self,
        camera: &Camera,
        meshes: &[GpuMesh],
        instances: &[Instance],
        pass: &mut wgpu::RenderPass<'_>,
    ) -> Result<SceneStats, SceneError> {
        let planes = camera.frustum_planes()?;
        let total = u32::try_from(instances.len()).map_err(|_| SceneError::DeviceLimit)?;
        self.counts.clear();
        self.counts.resize(meshes.len(), 0);
        self.visible.clear();
        for (index, instance) in instances.iter().enumerate() {
            if instance.mesh >= meshes.len() {
                return Err(SceneError::UnknownMesh(instance.mesh));
            }
            if !instance.model.iter().flatten().all(|v| v.is_finite())
                || !instance.color.iter().all(|v| v.is_finite())
            {
                return Err(SceneError::InvalidInstance(index));
            }
            let mesh = &meshes[instance.mesh];
            let world = transform_point(&instance.model, mesh.center());
            let world = if world[3].abs() > 1e-6 {
                [
                    world[0] / world[3],
                    world[1] / world[3],
                    world[2] / world[3],
                ]
            } else {
                [world[0], world[1], world[2]]
            };
            let radius = mesh.radius() * bounds_scale(&instance.model);
            if sphere_visible(&planes, world, radius) {
                self.visible.push(index as u32);
                self.counts[instance.mesh] += 1;
            }
        }
        let drawn = self.visible.len();
        let culled = instances.len() - drawn;
        if drawn == 0 {
            return Ok(SceneStats {
                instances: total,
                drawn: 0,
                culled: culled as u32,
                draw_calls: 0,
                triangles: 0,
                capacity: self.capacity as u32,
                slot: self.cursor as u8,
            });
        }
        self.offsets.clear();
        self.offsets.resize(meshes.len(), 0);
        self.write.clear();
        self.write.resize(meshes.len(), 0);
        let mut running = 0u32;
        for (index, &count) in self.counts.iter().enumerate() {
            self.offsets[index] = running;
            self.write[index] = running;
            running += count;
        }
        self.order.clear();
        self.order.resize(drawn, 0);
        for &index in &self.visible {
            let mesh = instances[index as usize].mesh;
            let position = self.write[mesh] as usize;
            self.order[position] = index;
            self.write[mesh] += 1;
        }
        self.grow(drawn)?;
        self.bytes.clear();
        self.bytes.reserve(drawn * INSTANCE_BYTES);
        for &index in &self.order {
            let instance = &instances[index as usize];
            for column in instance.model {
                for value in column {
                    push_f32(&mut self.bytes, value);
                }
            }
            for value in instance.color {
                push_f32(&mut self.bytes, value);
            }
        }
        let view_proj = camera.view_projection()?;
        let uniform = encode_uniform(&view_proj, self.light);
        let slot_index = self.cursor;
        self.cursor = (self.cursor + 1) % FRAMES_IN_FLIGHT;
        let slot = &self.slots[slot_index];
        self.queue
            .write_buffer(&slot.instances, 0, &self.bytes[..drawn * INSTANCE_BYTES]);
        self.queue.write_buffer(&slot.uniform, 0, &uniform);
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &slot.bind_group, &[]);
        let mut draw_calls = 0u32;
        let mut triangles = 0u64;
        for (mesh_index, mesh) in meshes.iter().enumerate() {
            let count = self.counts[mesh_index];
            if count == 0 {
                continue;
            }
            let offset = u64::from(self.offsets[mesh_index]) * INSTANCE_BYTES as u64;
            pass.set_vertex_buffer(0, mesh.vertices.slice(..));
            pass.set_vertex_buffer(1, slot.instances.slice(offset..));
            pass.set_index_buffer(mesh.indices.slice(..), wgpu::IndexFormat::Uint32);
            pass.draw_indexed(0..mesh.index_count, 0, 0..count);
            draw_calls += 1;
            triangles += u64::from(count) * u64::from(mesh.index_count / 3);
        }
        let slot = slot_index as u8;
        Ok(SceneStats {
            instances: total,
            drawn: drawn as u32,
            culled: culled as u32,
            draw_calls,
            triangles,
            capacity: self.capacity as u32,
            slot,
        })
    }
}
