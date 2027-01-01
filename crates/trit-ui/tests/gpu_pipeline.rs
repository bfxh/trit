#![cfg(feature = "gpu")]

use trit_ui::{
    Frame, Quad, Rect,
    gpu::{self, DEPTH_FORMAT, Renderer, SceneRenderer, SceneStats},
    rasterize,
    scene::{Camera, Instance, Mesh, Vertex},
};

const TARGET: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;

fn device() -> Option<(wgpu::Device, wgpu::Queue)> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = pollster::block_on(instance.request_adapter(&Default::default())).ok()?;
    pollster::block_on(adapter.request_device(&Default::default())).ok()
}

fn readback(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    texture: &wgpu::Texture,
    readback: &wgpu::Buffer,
    width: u32,
    height: u32,
) -> Vec<u8> {
    let row = width as usize * 4;
    let stride = row.next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT as usize);
    let slice = readback.slice(..);
    slice.map_async(wgpu::MapMode::Read, |status| status.expect("map readback"));
    device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
    let mapped = slice.get_mapped_range().unwrap();
    let mut pixels = Vec::with_capacity(row * height as usize);
    for line in mapped.chunks_exact(stride).take(height as usize) {
        pixels.extend_from_slice(&line[..row]);
    }
    drop(mapped);
    readback.unmap();
    let _ = (texture, queue);
    pixels
}

fn ui_readback(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    renderer: &mut Renderer,
    frame: &Frame,
) -> Vec<u8> {
    let size = wgpu::Extent3d {
        width: u32::from(frame.width),
        height: u32::from(frame.height),
        depth_or_array_layers: 1,
    };
    let texture = device.create_texture(&wgpu::TextureDescriptor {
        label: None,
        size,
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: TARGET,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
        view_formats: &[],
    });
    let view = texture.create_view(&Default::default());
    let row = size.width as usize * 4;
    let stride = row.next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT as usize);
    let readback_buffer = device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: (stride * size.height as usize) as u64,
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
        mapped_at_creation: false,
    });
    let mut encoder = device.create_command_encoder(&Default::default());
    {
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &view,
                resolve_target: None,
                depth_slice: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                    store: wgpu::StoreOp::Store,
                },
            })],
            ..Default::default()
        });
        renderer.draw(frame, &mut pass).unwrap();
    }
    encoder.copy_texture_to_buffer(
        texture.as_image_copy(),
        wgpu::TexelCopyBufferInfo {
            buffer: &readback_buffer,
            layout: wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(stride as u32),
                rows_per_image: Some(size.height),
            },
        },
        size,
    );
    queue.submit([encoder.finish()]);
    readback(
        device,
        queue,
        &texture,
        &readback_buffer,
        size.width,
        size.height,
    )
}

#[test]
fn persistent_ui_renderer_matches_cpu_and_reuses_slots() {
    let Some((device, queue)) = device() else {
        return;
    };
    let mut renderer = Renderer::new(&device, &queue, TARGET);
    let mut frame = Frame::new(32, 16);
    let vp = frame.viewport();
    frame.quads = vec![
        Quad::solid(vp, vp, [220, 40, 40, 255], 0),
        Quad::glyph(Rect::new(2, 2, 8, 8), vp, [40, 220, 40, 255], 0x7fff),
        Quad::solid(vp, vp, [0, 255, 0, 0], 0),
        Quad::solid(Rect::new(40, 0, 4, 4), vp, [0, 0, 255, 255], 0),
        Quad::glyph(Rect::new(2, 2, 8, 8), vp, [0, 0, 255, 255], 0),
    ];
    let expected = rasterize(&frame).unwrap();
    for iteration in 0..5 {
        let pixels = ui_readback(&device, &queue, &mut renderer, &frame);
        assert_eq!(pixels, expected);
        let stats = renderer.stats();
        assert_eq!(stats.quads, 5);
        assert_eq!(stats.drawn, 2);
        assert!(stats.capacity >= 2);
        assert_eq!(stats.slot, (iteration % gpu::FRAMES_IN_FLIGHT) as u8);
    }
    let mut many = Frame::new(32, 16);
    let viewport = many.viewport();
    for _ in 0..70 {
        many.quads
            .push(Quad::solid(viewport, viewport, [12, 34, 56, 255], 0));
    }
    let pixels = ui_readback(&device, &queue, &mut renderer, &many);
    assert_eq!(pixels, rasterize(&many).unwrap());
    assert_eq!(renderer.stats().drawn, 70);
    assert!(renderer.stats().capacity >= 70);
}

fn quad_mesh() -> Mesh {
    let normal = [0.0, 0.0, 1.0];
    Mesh::new(
        vec![
            Vertex {
                position: [-1.0, -1.0, 0.0],
                normal,
            },
            Vertex {
                position: [1.0, -1.0, 0.0],
                normal,
            },
            Vertex {
                position: [1.0, 1.0, 0.0],
                normal,
            },
            Vertex {
                position: [-1.0, 1.0, 0.0],
                normal,
            },
        ],
        vec![0, 1, 2, 0, 2, 3],
    )
    .unwrap()
}

struct SceneImage {
    pixels: Vec<u8>,
    stats: SceneStats,
}

fn scene_readback(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    renderer: &mut SceneRenderer,
    camera: &Camera,
    meshes: &[gpu::GpuMesh],
    instances: &[Instance],
    size: u32,
) -> SceneImage {
    let extent = wgpu::Extent3d {
        width: size,
        height: size,
        depth_or_array_layers: 1,
    };
    let color = device.create_texture(&wgpu::TextureDescriptor {
        label: None,
        size: extent,
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: TARGET,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
        view_formats: &[],
    });
    let depth = device.create_texture(&wgpu::TextureDescriptor {
        label: None,
        size: extent,
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: DEPTH_FORMAT,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
        view_formats: &[],
    });
    let color_view = color.create_view(&Default::default());
    let depth_view = depth.create_view(&Default::default());
    let row = size as usize * 4;
    let stride = row.next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT as usize);
    let readback_buffer = device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: (stride * size as usize) as u64,
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
        mapped_at_creation: false,
    });
    let mut encoder = device.create_command_encoder(&Default::default());
    let stats;
    {
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &color_view,
                resolve_target: None,
                depth_slice: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wgpu::Color::BLACK),
                    store: wgpu::StoreOp::Store,
                },
            })],
            depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                view: &depth_view,
                depth_ops: Some(wgpu::Operations {
                    load: wgpu::LoadOp::Clear(1.0),
                    store: wgpu::StoreOp::Store,
                }),
                stencil_ops: None,
            }),
            ..Default::default()
        });
        stats = renderer.draw(camera, meshes, instances, &mut pass).unwrap();
    }
    encoder.copy_texture_to_buffer(
        color.as_image_copy(),
        wgpu::TexelCopyBufferInfo {
            buffer: &readback_buffer,
            layout: wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(stride as u32),
                rows_per_image: Some(size),
            },
        },
        extent,
    );
    queue.submit([encoder.finish()]);
    let pixels = readback(device, queue, &color, &readback_buffer, size, size);
    SceneImage { pixels, stats }
}

fn center_pixel(image: &SceneImage, size: u32) -> [u8; 4] {
    let at = 4 * ((size as usize / 2) * size as usize + size as usize / 2);
    image.pixels[at..at + 4].try_into().unwrap()
}

#[test]
fn scene_renderer_depth_light_and_culling() {
    let Some((device, queue)) = device() else {
        return;
    };
    let mut renderer = SceneRenderer::new(&device, &queue, TARGET);
    renderer.set_light([0.0, 0.0, 1.0], 0.25).unwrap();
    assert!(renderer.set_light([0.0; 3], 0.5).is_err());
    let mesh = renderer.upload_mesh(&quad_mesh()).unwrap();
    assert_eq!(mesh.triangle_count(), 2);
    let camera = Camera::new([0.0, 0.0, 4.0], [0.0; 3], 1.0);
    let instances = vec![
        Instance::new(0, [0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 1.0]),
        Instance::new(0, [0.0, 0.0, -1.0], [0.0, 0.0, 1.0, 1.0]),
        Instance::new(0, [0.0, 0.0, 10.0], [0.0, 1.0, 0.0, 1.0]),
    ];
    let image = scene_readback(
        &device,
        &queue,
        &mut renderer,
        &camera,
        &[mesh],
        &instances,
        64,
    );
    assert_eq!(image.stats.instances, 3);
    assert_eq!(image.stats.drawn, 2);
    assert_eq!(image.stats.culled, 1);
    assert_eq!(image.stats.draw_calls, 1);
    assert_eq!(image.stats.triangles, 4);
    assert_eq!(center_pixel(&image, 64), [255, 0, 0, 255]);
}

#[test]
fn scene_renderer_batches_meshes_and_culls() {
    let Some((device, queue)) = device() else {
        return;
    };
    let mut renderer = SceneRenderer::new(&device, &queue, TARGET);
    renderer.set_light([0.0, 0.0, 1.0], 0.25).unwrap();
    let quad = quad_mesh();
    let meshes = [
        renderer.upload_mesh(&quad).unwrap(),
        renderer.upload_mesh(&quad).unwrap(),
    ];
    let camera = Camera::new([0.0, 0.0, 4.0], [0.0; 3], 1.0);
    let instances = vec![
        Instance::new(0, [0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 1.0]),
        Instance::new(1, [1.4, 0.0, -1.0], [0.0, 1.0, 0.0, 1.0]),
        Instance::new(0, [0.0, 0.0, 10.0], [0.0, 0.0, 1.0, 1.0]),
        Instance::new(1, [100.0, 0.0, 0.0], [1.0, 1.0, 1.0, 1.0]),
    ];
    let image = scene_readback(
        &device,
        &queue,
        &mut renderer,
        &camera,
        &meshes,
        &instances,
        64,
    );
    assert_eq!(image.stats.drawn, 2);
    assert_eq!(image.stats.culled, 2);
    assert_eq!(image.stats.draw_calls, 2);
    assert_eq!(image.stats.triangles, 4);
    assert_eq!(center_pixel(&image, 64)[0], 255);
    let green = 4 * (32 * 64 + 48);
    assert!(image.pixels[green + 1] > 100);
}
