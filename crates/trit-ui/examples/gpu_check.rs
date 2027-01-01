//! 可选设备对拍。找不到 adapter 时退出并报错，不影响默认测试。
#![forbid(unsafe_code)]

use trit_ui::{Frame, Quad, Rect, gpu::Renderer, rasterize};
use wgpu::{BufferUsages, TextureUsages};

mod inspector;

const TARGET: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;

fn compare(
    frame: &Frame,
    renderer: &mut Renderer,
    device: &wgpu::Device,
    queue: &wgpu::Queue,
) -> Result<u8, Box<dyn std::error::Error>> {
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
        usage: TextureUsages::RENDER_ATTACHMENT | TextureUsages::COPY_SRC,
        view_formats: &[],
    });
    let view = texture.create_view(&Default::default());
    let row = size.width * 4;
    let stride = row.next_multiple_of(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT);
    let readback = device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: u64::from(stride * size.height),
        usage: BufferUsages::COPY_DST | BufferUsages::MAP_READ,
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
        renderer.draw(frame, &mut pass)?;
    }
    encoder.copy_texture_to_buffer(
        texture.as_image_copy(),
        wgpu::TexelCopyBufferInfo {
            buffer: &readback,
            layout: wgpu::TexelCopyBufferLayout {
                offset: 0,
                bytes_per_row: Some(stride),
                rows_per_image: Some(size.height),
            },
        },
        size,
    );
    queue.submit([encoder.finish()]);
    let slice = readback.slice(..);
    slice.map_async(wgpu::MapMode::Read, |status| status.expect("map readback"));
    device.poll(wgpu::PollType::wait_indefinitely())?;
    let mapped = slice.get_mapped_range()?;
    let expected = rasterize(frame)?;
    assert_eq!(mapped.len(), (stride * size.height) as usize);
    let max_delta = mapped
        .chunks_exact(stride as usize)
        .flat_map(|bytes| &bytes[..row as usize])
        .zip(&expected)
        .map(|(a, b)| a.abs_diff(*b))
        .max()
        .unwrap();
    println!(
        "quads={} bytes={} max_delta={max_delta}",
        frame.quads.len(),
        expected.len()
    );
    drop(mapped);
    readback.unmap();
    Ok(max_delta)
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = pollster::block_on(instance.request_adapter(&Default::default()))?;
    println!("adapter = {:?}", adapter.get_info().name);
    let (device, queue) = pollster::block_on(adapter.request_device(&Default::default()))?;
    let mut renderer = Renderer::new(&device, &queue, TARGET);
    for alpha in [255, 129] {
        let mut frame = Frame::new(128, 64);
        let v = frame.viewport();
        frame.quads.push(Quad::solid(
            Rect::new(-9, 5, 82, 55),
            v,
            [17, 181, 230, 255],
            18,
        ));
        frame.quads.push(Quad::solid(
            Rect::new(46, -1, 77, 63),
            Rect::new(49, 0, 90, 51),
            [225, 48, 130, alpha],
            100,
        ));
        frame.quads.push(Quad::glyph(
            Rect::new(19, 9, 34, 47),
            Rect::new(22, 6, 55, 43),
            [255, 198, 99, alpha],
            0xdead_beef_0000_5bea,
        ));
        print!("alpha={alpha} ");
        assert!(compare(&frame, &mut renderer, &device, &queue)? <= u8::from(alpha < 255));
    }

    let mut app = inspector::Inspector::new();
    for action in std::iter::once(None).chain(app.sequence().map(Some)) {
        if let Some(input) = action {
            app.send(input);
        }
        print!("scene={action:?} ");
        assert_eq!(compare(&app.ui.frame(), &mut renderer, &device, &queue)?, 0);
    }
    assert_eq!(app.value, 46);
    Ok(())
}
