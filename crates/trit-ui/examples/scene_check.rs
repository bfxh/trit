//! 3D 网格管线演示：光照、深度、批量实例与可选 PPM 输出。
#![forbid(unsafe_code)]

use std::{
    env,
    error::Error,
    fs::File,
    io::{BufWriter, Write},
    path::Path,
    time::Instant,
};

use trit_ui::{
    gpu::{DEPTH_FORMAT, GpuMesh, SceneRenderer, SceneStats},
    scene::{Camera, Instance, Mesh, Vertex},
};

const WIDTH: u32 = 960;
const HEIGHT: u32 = 540;
const FLOOR_Y: f32 = -0.75;
const COLORS: [[f32; 4]; 8] = [
    [0.16, 0.78, 0.72, 1.0],
    [0.95, 0.55, 0.18, 1.0],
    [0.88, 0.28, 0.45, 1.0],
    [0.27, 0.54, 0.93, 1.0],
    [0.57, 0.82, 0.25, 1.0],
    [0.94, 0.78, 0.26, 1.0],
    [0.55, 0.39, 0.88, 1.0],
    [0.92, 0.32, 0.25, 1.0],
];

fn push_quad(
    vertices: &mut Vec<Vertex>,
    indices: &mut Vec<u32>,
    corners: [[f32; 3]; 4],
    normal: [f32; 3],
) {
    let base = vertices.len() as u32;
    for position in corners {
        vertices.push(Vertex { position, normal });
    }
    indices.extend([base, base + 1, base + 2, base, base + 2, base + 3]);
}

fn cube() -> Mesh {
    let h = 0.5;
    let mut vertices = Vec::new();
    let mut indices = Vec::new();
    push_quad(
        &mut vertices,
        &mut indices,
        [[-h, -h, h], [h, -h, h], [h, h, h], [-h, h, h]],
        [0.0, 0.0, 1.0],
    );
    push_quad(
        &mut vertices,
        &mut indices,
        [[h, -h, -h], [-h, -h, -h], [-h, h, -h], [h, h, -h]],
        [0.0, 0.0, -1.0],
    );
    push_quad(
        &mut vertices,
        &mut indices,
        [[h, -h, h], [h, -h, -h], [h, h, -h], [h, h, h]],
        [1.0, 0.0, 0.0],
    );
    push_quad(
        &mut vertices,
        &mut indices,
        [[-h, -h, -h], [-h, -h, h], [-h, h, h], [-h, h, -h]],
        [-1.0, 0.0, 0.0],
    );
    push_quad(
        &mut vertices,
        &mut indices,
        [[-h, h, h], [h, h, h], [h, h, -h], [-h, h, -h]],
        [0.0, 1.0, 0.0],
    );
    push_quad(
        &mut vertices,
        &mut indices,
        [[-h, -h, -h], [h, -h, -h], [h, -h, h], [-h, -h, h]],
        [0.0, -1.0, 0.0],
    );
    Mesh::new(vertices, indices).expect("valid cube")
}

fn floor() -> Mesh {
    let e = 20.0;
    let y = FLOOR_Y;
    let mut vertices = Vec::new();
    let mut indices = Vec::new();
    push_quad(
        &mut vertices,
        &mut indices,
        [[-e, y, -e], [-e, y, e], [e, y, e], [e, y, -e]],
        [0.0, 1.0, 0.0],
    );
    Mesh::new(vertices, indices).expect("valid floor")
}

fn scaled_translation(scale: [f32; 3], translation: [f32; 3]) -> [[f32; 4]; 4] {
    [
        [scale[0], 0.0, 0.0, 0.0],
        [0.0, scale[1], 0.0, 0.0],
        [0.0, 0.0, scale[2], 0.0],
        [translation[0], translation[1], translation[2], 1.0],
    ]
}

fn scene_instances() -> Vec<Instance> {
    let mut instances = Vec::new();
    for gx in 0..10_i32 {
        for gz in 0..10_i32 {
            let x = (gx as f32 - 4.5) * 1.32;
            let z = (gz as f32 - 4.5) * 1.32 - 1.2;
            let h = 0.5 + ((gx * 7 + gz * 11).rem_euclid(8)) as f32 * 0.26;
            let color = COLORS[((gx * 3 + gz * 5).rem_euclid(8)) as usize];
            instances.push(Instance::with_model(
                0,
                scaled_translation([0.52, h, 0.52], [x, FLOOR_Y + h * 0.5, z]),
                color,
            ));
        }
    }
    instances.push(Instance::with_model(
        1,
        scaled_translation([1.0, 1.0, 1.0], [0.0, 0.0, 0.0]),
        [0.12, 0.14, 0.18, 1.0],
    ));
    instances
}

struct Target {
    color: wgpu::Texture,
    depth: wgpu::Texture,
    color_view: wgpu::TextureView,
    depth_view: wgpu::TextureView,
    readback: wgpu::Buffer,
    stride: usize,
}

impl Target {
    fn new(device: &wgpu::Device) -> Self {
        let extent = wgpu::Extent3d {
            width: WIDTH,
            height: HEIGHT,
            depth_or_array_layers: 1,
        };
        let color = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("trit-scene target"),
            size: extent,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: wgpu::TextureFormat::Rgba8Unorm,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
            view_formats: &[],
        });
        let depth = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("trit-scene depth"),
            size: extent,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: DEPTH_FORMAT,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
            view_formats: &[],
        });
        let row = WIDTH as usize * 4;
        let stride = row.next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT as usize);
        let readback = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("trit-scene readback"),
            size: (stride * HEIGHT as usize) as u64,
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        let color_view = color.create_view(&Default::default());
        let depth_view = depth.create_view(&Default::default());
        Self {
            color,
            depth,
            color_view,
            depth_view,
            readback,
            stride,
        }
    }
}

struct Demo {
    device: wgpu::Device,
    queue: wgpu::Queue,
    renderer: SceneRenderer,
    camera: Camera,
    meshes: Vec<GpuMesh>,
    instances: Vec<Instance>,
    target: Target,
    last: SceneStats,
}

impl Demo {
    fn draw(&mut self, map: bool) -> Result<Option<Vec<u8>>, Box<dyn Error>> {
        let mut encoder = self.device.create_command_encoder(&Default::default());
        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("trit-scene"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &self.target.color_view,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::BLACK),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                    view: &self.target.depth_view,
                    depth_ops: Some(wgpu::Operations {
                        load: wgpu::LoadOp::Clear(1.0),
                        store: wgpu::StoreOp::Store,
                    }),
                    stencil_ops: None,
                }),
                ..Default::default()
            });
            self.last =
                self.renderer
                    .draw(&self.camera, &self.meshes, &self.instances, &mut pass)?;
        }
        if map {
            encoder.copy_texture_to_buffer(
                self.target.color.as_image_copy(),
                wgpu::TexelCopyBufferInfo {
                    buffer: &self.target.readback,
                    layout: wgpu::TexelCopyBufferLayout {
                        offset: 0,
                        bytes_per_row: Some(self.target.stride as u32),
                        rows_per_image: Some(HEIGHT),
                    },
                },
                wgpu::Extent3d {
                    width: WIDTH,
                    height: HEIGHT,
                    depth_or_array_layers: 1,
                },
            );
        }
        self.queue.submit([encoder.finish()]);
        self.device.poll(wgpu::PollType::wait_indefinitely())?;
        let pixels = if map {
            let slice = self.target.readback.slice(..);
            slice.map_async(wgpu::MapMode::Read, |result| result.expect("map"));
            self.device.poll(wgpu::PollType::wait_indefinitely())?;
            let mapped = slice.get_mapped_range()?;
            let row = WIDTH as usize * 4;
            let mut pixels = Vec::with_capacity(row * HEIGHT as usize);
            for line in mapped
                .chunks_exact(self.target.stride)
                .take(HEIGHT as usize)
            {
                pixels.extend_from_slice(&line[..row]);
            }
            drop(mapped);
            self.target.readback.unmap();
            Some(pixels)
        } else {
            None
        };
        let _ = (&self.target.color, &self.target.depth);
        Ok(pixels)
    }
}

fn write_ppm(path: &Path, pixels: &[u8]) -> std::io::Result<()> {
    let mut out = BufWriter::new(File::create_new(path)?);
    writeln!(out, "P6\n{WIDTH} {HEIGHT}\n255")?;
    for pixel in pixels.as_chunks::<4>().0 {
        out.write_all(&pixel[..3])?;
    }
    out.flush()
}

fn main() -> Result<(), Box<dyn Error>> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = pollster::block_on(instance.request_adapter(&Default::default()))?;
    println!("adapter = {:?}", adapter.get_info().name);
    let (device, queue) = pollster::block_on(adapter.request_device(&Default::default()))?;
    let mut renderer = SceneRenderer::new(&device, &queue, wgpu::TextureFormat::Rgba8Unorm);
    renderer.set_light([0.45, 0.85, 0.25], 0.22)?;
    let cube = renderer.upload_mesh(&cube())?;
    let floor = renderer.upload_mesh(&floor())?;
    let target = Target::new(&device);
    let mut demo = Demo {
        device,
        queue,
        renderer,
        camera: Camera::new(
            [0.0, 5.2, 10.0],
            [0.0, 1.0, -1.5],
            WIDTH as f32 / HEIGHT as f32,
        )
        .with_fov(48.0_f32.to_radians())
        .with_clip(0.1, 100.0),
        meshes: vec![cube, floor],
        instances: scene_instances(),
        target,
        last: SceneStats::default(),
    };
    let mut samples = Vec::new();
    for frame in 0..9 {
        let started = Instant::now();
        demo.draw(false)?;
        let elapsed = started.elapsed().as_secs_f64() * 1000.0;
        if frame >= 2 {
            samples.push(elapsed);
        }
    }
    samples.sort_by(f64::total_cmp);
    let median = samples[samples.len() / 2];
    println!(
        "scene 960x540 instances={} drawn={} culled={} draw_calls={} triangles={} median_ms={median:.3}",
        demo.last.instances,
        demo.last.drawn,
        demo.last.culled,
        demo.last.draw_calls,
        demo.last.triangles
    );
    if let Some(arg) = env::args_os().nth(1) {
        let pixels = demo.draw(true)?;
        write_ppm(Path::new(&arg), pixels.as_deref().expect("mapped pixels"))?;
        println!("wrote {}", Path::new(&arg).display());
    }
    Ok(())
}
