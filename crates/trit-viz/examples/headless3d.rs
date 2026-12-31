use std::fs::OpenOptions;
use std::io::Write;

use trit_ui::{Node, Palette, Style, Ui};
use trit_viz::{Camera, Color, Image, LineBatch, Mesh, PointBatch, Scene3D, Vertex3};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let width = 480;
    let height = 360;
    let camera = Camera::perspective(
        [3.4, 2.6, 4.2],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        42.0,
        0.1,
        50.0,
    )?;
    let mut scene = Scene3D::new(width, height, camera)?;
    scene.background = [12, 17, 26, 255];

    let surface = surface_mesh(17, 17);
    let surface_vertices = surface.vertices.len();
    let surface_triangles = surface.indices.len() / 3;
    scene.add_mesh(surface);

    let scatter = scatter_points(160);
    let scatter_count = scatter.vertices.len();
    scene.add_points(scatter);

    scene.add_lines(axes());

    let mut ui = Ui::new(
        width,
        height,
        Node::panel("hud").style(Style::new().padding(8)),
    );
    let card = ui.add(
        ui.root(),
        Node::panel("legend").style(
            Style::new()
                .width(190)
                .height(38)
                .padding(4)
                .gap(1)
                .palette(Palette::default().background([8, 12, 20, 225])),
        ),
    );
    ui.add(card, Node::label("trit-viz · 3D scatter"));
    ui.add(card, Node::label("surface mesh + axes + HUD"));

    let image = scene.render_cpu_with_hud(&mut ui)?;
    let checksum = fnv1a(&image.rgba);
    println!(
        "{width}x{height}, {surface_vertices} surface vertices, {surface_triangles} triangles, \
         {scatter_count} points, checksum={checksum:016x}"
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

fn surface_mesh(columns: usize, rows: usize) -> Mesh {
    let mut vertices = Vec::with_capacity(columns * rows);
    for row in 0..rows {
        let v = row as f64 / (rows - 1) as f64;
        let y = -1.4 + 2.8 * v;
        for column in 0..columns {
            let u = column as f64 / (columns - 1) as f64;
            let x = -1.4 + 2.8 * u;
            let z = 0.48 * (x * 1.4).sin() * (y * 1.5).cos() - 0.18 * (x * x + y * y);
            vertices.push(Vertex3::new([x, y, z], colormap((z + 0.8) / 1.6)));
        }
    }
    let mut indices = Vec::new();
    for row in 0..rows - 1 {
        for column in 0..columns - 1 {
            let a = (row * columns + column) as u32;
            let b = (row * columns + column + 1) as u32;
            let c = ((row + 1) * columns + column) as u32;
            let d = ((row + 1) * columns + column + 1) as u32;
            indices.extend_from_slice(&[a, b, c, b, d, c]);
        }
    }
    Mesh::new(vertices, indices).expect("generated surface is valid")
}

fn scatter_points(count: usize) -> PointBatch {
    let mut vertices = Vec::with_capacity(count);
    let mut state = 0x9e37_79b9_7f4a_7c15_u64;
    for index in 0..count {
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        let r1 = unit(state);
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        let r2 = unit(state);
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        let r3 = unit(state);
        let angle = index as f64 * 2.399_963_229_728_653 + r1;
        let radius = 1.15 + 0.38 * r2;
        let x = angle.cos() * radius + (r3 - 0.5) * 0.18;
        let y = angle.sin() * radius * 0.72 + (r1 - 0.5) * 0.18;
        let z = 0.58 * r3 + 0.25 * (angle * 1.7).sin() + 0.42;
        vertices.push(Vertex3::new([x, y, z], [255, 146, 68, 255]));
    }
    PointBatch::new(vertices, 2)
}

fn axes() -> LineBatch {
    let red = [255, 84, 84, 255];
    let green = [84, 230, 120, 255];
    let blue = [88, 156, 255, 255];
    let origin = [-1.65, -1.45, -0.55];
    let vertices = vec![
        Vertex3::new(origin, red),
        Vertex3::new([-0.15, -1.45, -0.55], red),
        Vertex3::new(origin, green),
        Vertex3::new([-1.65, -0.15, -0.55], green),
        Vertex3::new(origin, blue),
        Vertex3::new([-1.65, -1.45, 0.65], blue),
    ];
    LineBatch::new(vertices, vec![0, 1, 2, 3, 4, 5], 2).expect("valid axes")
}

fn colormap(t: f64) -> Color {
    let t = t.clamp(0.0, 1.0);
    let stops: [[f64; 3]; 4] = [
        [36.0, 72.0, 196.0],
        [34.0, 190.0, 196.0],
        [248.0, 206.0, 68.0],
        [224.0, 62.0, 54.0],
    ];
    let scaled = t * 3.0;
    let index = (scaled.floor() as usize).min(2);
    let local = scaled - index as f64;
    let a = stops[index];
    let b = stops[index + 1];
    let channel = |i: usize| (a[i] + (b[i] - a[i]) * local).round() as u8;
    [channel(0), channel(1), channel(2), 255]
}

fn unit(mut state: u64) -> f64 {
    state ^= state >> 12;
    state ^= state << 25;
    state ^= state >> 27;
    let value = state.wrapping_mul(2_685_821_657_736_338_717);
    (value >> 11) as f64 / (1u64 << 53) as f64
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
