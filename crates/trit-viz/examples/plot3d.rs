use std::fs::OpenOptions;
use std::io::Write;

use trit_ui::Frame;
use trit_viz::{
    Antialias, Axes3D, CameraRig, ColorMap, Image, Mesh, Projection, RenderOptions, Scene3D,
    Vertex3, paint_colorbar, paint_legend, paint_text,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let width = 640;
    let height = 480;
    let projection = Projection::Perspective {
        fov_y_deg: 40.0,
        near: 0.1,
        far: 50.0,
    };
    let rig = CameraRig::new([0.0, 0.0, 0.0], 6.2, 35.0, 28.0, projection)?;
    let camera = rig.camera()?;
    let mut scene = Scene3D::new(width, height, camera)?;
    scene.background = [10, 14, 22, 255];

    let map = ColorMap::viridis();
    let (surface, low, high) = surface_mesh(&map);
    let triangles = surface.indices.len() / 3;
    let vertices = surface.vertices.len();
    scene.add_mesh(surface);

    let axes = Axes3D::new([-1.8, -1.8, -1.0], [1.8, 1.8, 1.2])?.with_ticks([4, 4, 3])?;
    let mut axis_lines = axes.lines()?;
    axis_lines.width = 1;
    scene.add_lines(axis_lines);

    let mut frame: Frame = axes.overlay(&camera, width, height)?;
    paint_text(
        &mut frame,
        18,
        14,
        2,
        [232, 238, 248, 255],
        "TRIT-VIZ PLOT3D",
    );
    paint_colorbar(&mut frame, width as i32 - 86, 62, 12, 170, &map, low, high)?;
    paint_legend(
        &mut frame,
        18,
        height as i32 - 48,
        &[(map.sample(0.8), "SURFACE"), (map.sample(0.35), "LOW")],
    );

    let image = RenderOptions::new()
        .with_antialias(Antialias::Supersample2)
        .render_with_frame(&scene, &frame)?;
    println!(
        "{width}x{height}, {vertices} surface vertices, {triangles} triangles, \
         checksum={}",
        fnv1a(&image.rgba)
    );
    match std::env::args().nth(1) {
        Some(path) => {
            write_ppm(&path, &image)?;
            println!("wrote {path}");
        }
        None => println!("no output path; pass one to write a PPM"),
    }
    Ok(())
}

fn surface_mesh(map: &ColorMap) -> (Mesh, f64, f64) {
    let columns = 31;
    let rows = 31;
    let mut positions = Vec::with_capacity(columns * rows);
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    for row in 0..rows {
        let y = -1.6 + 3.2 * row as f64 / (rows - 1) as f64;
        for column in 0..columns {
            let x = -1.6 + 3.2 * column as f64 / (columns - 1) as f64;
            let z = 0.5 * (1.8 * x).sin() * (1.8 * y).cos() - 0.12 * (x * x + y * y);
            low = low.min(z);
            high = high.max(z);
            positions.push([x, y, z]);
        }
    }
    let vertices = positions
        .into_iter()
        .map(|position| {
            let t = (position[2] - low) / (high - low);
            Vertex3::new(position, map.sample(t))
        })
        .collect();
    let mut indices = Vec::new();
    for row in 0..rows - 1 {
        for column in 0..columns - 1 {
            let a = (row * columns + column) as u32;
            let b = a + 1;
            let c = a + columns as u32;
            let d = c + 1;
            indices.extend_from_slice(&[a, b, c, b, d, c]);
        }
    }
    let mesh = Mesh::new(vertices, indices).expect("generated surface is valid");
    (mesh, low, high)
}

fn fnv1a(bytes: &[u8]) -> u64 {
    let mut hash = 14_695_981_039_346_656_037_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(1_099_511_628_211);
    }
    hash
}

fn write_ppm(path: &str, image: &Image) -> Result<(), Box<dyn std::error::Error>> {
    let mut file = OpenOptions::new().write(true).create_new(true).open(path)?;
    write!(file, "P6\n{} {}\n255\n", image.width, image.height)?;
    for pixel in image.rgba.as_chunks::<4>().0 {
        file.write_all(&pixel[..3])?;
    }
    Ok(())
}
