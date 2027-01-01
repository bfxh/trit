//! UI 与 3D 管线的同机提交基准：记录中位帧耗时与绘制统计。
#![forbid(unsafe_code)]

use std::{error::Error, time::Instant};

use trit_ui::{
    Frame, Quad, Rect,
    gpu::{DEPTH_FORMAT, RenderStats, Renderer, SceneRenderer, SceneStats},
    scene::{Camera, Instance, Mesh, Vertex},
};

const WIDTH: u32 = 960;
const HEIGHT: u32 = 540;
const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;

fn ui_frame(count: usize) -> Frame {
    let mut frame = Frame::new(WIDTH as u16, HEIGHT as u16);
    let viewport = frame.viewport();
    let (cols, rows, cell_w, cell_h, w, h) = if count <= 160 {
        (20usize, 8usize, 48i32, 67i32, 34u16, 48u16)
    } else {
        (100usize, 100usize, 9i32, 5i32, 5u16, 3u16)
    };
    for index in 0..count.min(cols * rows) {
        let col = (index % cols) as i32;
        let row = (index / cols) as i32;
        let color = [
            (40 + index * 7 % 200) as u8,
            (80 + index * 11 % 160) as u8,
            (120 + index * 13 % 120) as u8,
            255,
        ];
        frame.quads.push(Quad::solid(
            Rect::new(col * cell_w + 4, row * cell_h + 4, w, h),
            viewport,
            color,
            2,
        ));
    }
    frame
}

fn target(
    device: &wgpu::Device,
    with_depth: bool,
) -> (wgpu::Texture, wgpu::TextureView, Option<wgpu::TextureView>) {
    let extent = wgpu::Extent3d {
        width: WIDTH,
        height: HEIGHT,
        depth_or_array_layers: 1,
    };
    let color = device.create_texture(&wgpu::TextureDescriptor {
        label: Some("trit-bench target"),
        size: extent,
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: FORMAT,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
        view_formats: &[],
    });
    let color_view = color.create_view(&Default::default());
    let depth_view = with_depth.then(|| {
        let depth = device.create_texture(&wgpu::TextureDescriptor {
            label: Some("trit-bench depth"),
            size: extent,
            mip_level_count: 1,
            sample_count: 1,
            dimension: wgpu::TextureDimension::D2,
            format: DEPTH_FORMAT,
            usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
            view_formats: &[],
        });
        depth.create_view(&Default::default())
    });
    (color, color_view, depth_view)
}

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(f64::total_cmp);
    samples[samples.len() / 2]
}

fn bench_ui(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    frame: &Frame,
) -> Result<(f64, RenderStats), Box<dyn Error>> {
    let mut renderer = Renderer::new(device, queue, FORMAT);
    let (_texture, view, _) = target(device, false);
    let mut samples = Vec::new();
    for iteration in 0..9 {
        let started = Instant::now();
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
            renderer.draw(frame, &mut pass)?;
        }
        queue.submit([encoder.finish()]);
        device.poll(wgpu::PollType::wait_indefinitely())?;
        if iteration >= 2 {
            samples.push(started.elapsed().as_secs_f64() * 1000.0);
        }
    }
    Ok((median(&mut samples), renderer.stats()))
}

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

fn bench_scene(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
) -> Result<(f64, SceneStats), Box<dyn Error>> {
    let mut renderer = SceneRenderer::new(device, queue, FORMAT);
    let mesh = renderer.upload_mesh(&cube())?;
    let mut instances = Vec::new();
    for gx in 0..32_i32 {
        for gz in 0..32_i32 {
            let x = (gx as f32 - 15.5) * 0.78;
            let z = (gz as f32 - 15.5) * 0.78;
            let h = 0.5 + ((gx * 5 + gz * 7).rem_euclid(5)) as f32 * 0.2;
            instances.push(Instance::with_model(
                0,
                [
                    [0.32, 0.0, 0.0, 0.0],
                    [0.0, h, 0.0, 0.0],
                    [0.0, 0.0, 0.32, 0.0],
                    [x, h * 0.5, z, 1.0],
                ],
                [
                    0.2 + (gx as f32) * 0.02,
                    0.55,
                    0.35 + (gz as f32) * 0.015,
                    1.0,
                ],
            ));
        }
    }
    let camera = Camera::new(
        [0.0, 11.0, 26.0],
        [0.0, 0.0, 0.0],
        WIDTH as f32 / HEIGHT as f32,
    )
    .with_fov(55.0_f32.to_radians());
    let (_texture, view, depth) = target(device, true);
    let depth = depth.expect("depth target");
    let mut samples = Vec::new();
    let mut last = SceneStats::default();
    for iteration in 0..9 {
        let started = Instant::now();
        let mut encoder = device.create_command_encoder(&Default::default());
        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &view,
                    resolve_target: None,
                    depth_slice: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::BLACK),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: Some(wgpu::RenderPassDepthStencilAttachment {
                    view: &depth,
                    depth_ops: Some(wgpu::Operations {
                        load: wgpu::LoadOp::Clear(1.0),
                        store: wgpu::StoreOp::Store,
                    }),
                    stencil_ops: None,
                }),
                ..Default::default()
            });
            last = renderer.draw(&camera, std::slice::from_ref(&mesh), &instances, &mut pass)?;
        }
        queue.submit([encoder.finish()]);
        device.poll(wgpu::PollType::wait_indefinitely())?;
        if iteration >= 2 {
            samples.push(started.elapsed().as_secs_f64() * 1000.0);
        }
    }
    Ok((median(&mut samples), last))
}

fn main() -> Result<(), Box<dyn Error>> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = pollster::block_on(instance.request_adapter(&Default::default()))?;
    println!("adapter = {:?}", adapter.get_info().name);
    let (device, queue) = pollster::block_on(adapter.request_device(&Default::default()))?;
    let frame = ui_frame(160);
    let (ms, stats) = bench_ui(&device, &queue, &frame)?;
    println!(
        "ui_160 960x540 median_ms={ms:.3} quads={} drawn={} capacity={}",
        stats.quads, stats.drawn, stats.capacity
    );
    let frame = ui_frame(10_000);
    let (ms, stats) = bench_ui(&device, &queue, &frame)?;
    println!(
        "ui_10000 960x540 median_ms={ms:.3} quads={} drawn={} capacity={}",
        stats.quads, stats.drawn, stats.capacity
    );
    let (ms, stats) = bench_scene(&device, &queue)?;
    println!(
        "scene_1024 960x540 median_ms={ms:.3} drawn={} culled={} draw_calls={} triangles={}",
        stats.drawn, stats.culled, stats.draw_calls, stats.triangles
    );
    Ok(())
}
