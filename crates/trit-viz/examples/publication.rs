use trit_viz::{
    Antialias, Axes3D, CameraRig, ColorMap, ColorMapPreset, FeatureGate, Font, Lighting, Mesh,
    Projection, RenderOptions, Scene3D, TextAlign, TextStyle, Vertex3, draw_colorbar, draw_legend,
    draw_text, shade_mesh, write_bmp, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let width = 640;
    let height = 480;
    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        7.0,
        35.0,
        29.0,
        Projection::Perspective {
            fov_y_deg: 40.0,
            near: 0.1,
            far: 40.0,
        },
    )?
    .camera()?;
    let mut scene = Scene3D::new(width, height, camera)?;
    scene.background = [10, 14, 22, 255];

    let map = ColorMapPreset::Plasma.build();
    let (surface, low, high) = surface(&map);
    let light = Lighting::new([0.35, 0.75, 0.55], 0.32, 0.68)?;
    scene.add_mesh(shade_mesh(&surface, &light, true)?);

    let axes = Axes3D::new([-1.9, -1.4, -1.9], [1.9, 1.0, 1.9])?
        .with_ticks([4, 4, 3])?
        .with_labels(["X", "Y", "Z"]);
    let mut lines = axes.lines()?;
    lines.width = 1;
    scene.add_lines(lines);

    let gate = FeatureGate::new(&scene)?
        .with_options(RenderOptions::new().with_antialias(Antialias::Supersample2));
    let style = TextStyle::new(13, [232, 238, 248, 255]);
    let mut image = gate.render_with_labels(&scene, &axes, &font, &style)?;
    draw_text(
        &mut image,
        &font,
        20,
        14,
        &TextStyle::new(20, [240, 244, 252, 255]),
        "TRIT-VIZ PUBLICATION",
    );
    draw_colorbar(
        &mut image,
        width as i32 - 100,
        72,
        14,
        190,
        &map,
        low,
        high,
        &font,
        &style,
    )?;
    draw_legend(
        &mut image,
        20,
        56,
        &[(map.sample(0.8), "surface"), (map.sample(0.35), "low")],
        &font,
        &style.with_align(TextAlign::Left),
    )?;

    println!(
        "{}x{} publication preview, {} triangles, height range {:.3}..{:.3}",
        image.width,
        image.height,
        surface.indices.len() / 3,
        low,
        high
    );
    if let Some(path) = std::env::args().nth(1) {
        if path.ends_with(".bmp") {
            write_bmp(&path, &image)?;
        } else {
            write_png(&path, &image)?;
        }
        println!("wrote {path}");
    }
    Ok(())
}

fn surface(map: &ColorMap) -> (Mesh, f64, f64) {
    let columns = 41;
    let rows = 41;
    let mut positions = Vec::with_capacity(columns * rows);
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    for row in 0..rows {
        let y = -1.7 + 3.4 * row as f64 / (rows - 1) as f64;
        for column in 0..columns {
            let x = -1.7 + 3.4 * column as f64 / (columns - 1) as f64;
            let height = 0.8 * (1.8 * x).sin() * (1.7 * y).cos() - 0.12 * (x * x + y * y);
            low = low.min(height);
            high = high.max(height);
            // trit-viz 相机是 Y 轴向上；把标量高度放在 Y，输入平面放在 X/Z。
            positions.push([x, height, y]);
        }
    }
    let vertices = positions
        .into_iter()
        .map(|position| {
            let t = (position[2] - low) / (high - low);
            Vertex3::new(position, map.sample(t))
        })
        .collect();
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
    let mesh = Mesh::new(vertices, indices).expect("generated surface is valid");
    (mesh, low, high)
}
