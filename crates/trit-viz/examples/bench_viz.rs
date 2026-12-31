use std::time::Instant;

use trit_viz::{
    Antialias, CameraRig, ColorMapPreset, Lighting, Mesh, Projection, RenderOptions, Scene3D,
    Vertex3, Volume, VolumeShading,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let started = Instant::now();
    let mesh = grid_surface(401, 401);
    let mesh_ms = started.elapsed().as_secs_f64() * 1e3;
    println!(
        "mesh: {} vertices, {} triangles, built in {mesh_ms:.2} ms",
        mesh.vertices.len(),
        mesh.indices.len() / 3
    );

    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        5.5,
        35.0,
        28.0,
        Projection::Perspective {
            fov_y_deg: 40.0,
            near: 0.1,
            far: 40.0,
        },
    )?
    .camera()?;
    let mut scene = Scene3D::new(640, 480, camera)?;
    scene.background = [10, 14, 22, 255];
    scene.add_mesh(mesh);
    let started = Instant::now();
    let image = RenderOptions::new().render(&scene)?;
    println!(
        "raster 640x480: {:.2} ms, checksum={}",
        started.elapsed().as_secs_f64() * 1e3,
        fnv1a(&image.rgba)
    );
    let started = Instant::now();
    let supersampled = RenderOptions::new()
        .with_antialias(Antialias::Supersample2)
        .render(&scene)?;
    println!(
        "raster 640x480 @2x supersample: {:.2} ms, checksum={}",
        started.elapsed().as_secs_f64() * 1e3,
        fnv1a(&supersampled.rgba)
    );

    let dims = 128;
    let started = Instant::now();
    let volume = sphere_volume(dims);
    let built_ms = started.elapsed().as_secs_f64() * 1e3;
    let started = Instant::now();
    let map = ColorMapPreset::Viridis.build();
    let light = Lighting::new([0.4, 0.8, 0.6], 0.25, 0.75)?;
    let shaded = volume.shaded_isosurface(0.0, &map, &light, true)?;
    println!(
        "volume {dims}^3 ({} samples): built in {built_ms:.2} ms, shaded isosurface {} vertices / {} triangles in {:.2} ms",
        volume.values.len(),
        shaded.vertices.len(),
        shaded.indices.len() / 3,
        started.elapsed().as_secs_f64() * 1e3
    );
    Ok(())
}

fn grid_surface(columns: usize, rows: usize) -> Mesh {
    let mut vertices = Vec::with_capacity(columns * rows);
    for row in 0..rows {
        let y = -1.7 + 3.4 * row as f64 / (rows - 1) as f64;
        for column in 0..columns {
            let x = -1.7 + 3.4 * column as f64 / (columns - 1) as f64;
            let z = 0.45 * (1.9 * x).sin() * (1.7 * y).cos() - 0.1 * (x * x + y * y);
            vertices.push(Vertex3::new(
                [x, y, z],
                [80 + ((x + 1.7) * 40.0) as u8, 120, 200, 255],
            ));
        }
    }
    let mut indices = Vec::with_capacity((columns - 1) * (rows - 1) * 6);
    for row in 0..rows - 1 {
        for column in 0..columns - 1 {
            let a = (row * columns + column) as u32;
            let b = a + 1;
            let c = a + columns as u32;
            let d = c + 1;
            indices.extend_from_slice(&[a, b, c, b, d, c]);
        }
    }
    Mesh::new(vertices, indices).expect("generated grid mesh is valid")
}

fn sphere_volume(dims: usize) -> Volume {
    let mut values = Vec::with_capacity(dims * dims * dims);
    for z in 0..dims {
        let pz = -1.2 + 2.4 * z as f64 / (dims - 1) as f64;
        for y in 0..dims {
            let py = -1.2 + 2.4 * y as f64 / (dims - 1) as f64;
            for x in 0..dims {
                let px = -1.2 + 2.4 * x as f64 / (dims - 1) as f64;
                values.push((px * px + py * py + pz * pz).sqrt() - 0.75);
            }
        }
    }
    let spacing = [2.4 / (dims - 1) as f64; 3];
    Volume::new([dims; 3], values, [-1.2; 3], spacing).expect("generated volume is valid")
}

fn fnv1a(bytes: &[u8]) -> u64 {
    let mut hash = 14_695_981_039_346_656_037_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(1_099_511_628_211);
    }
    hash
}
