use trit_viz::{
    Axes3D, Camera, ColorMapPreset, Font, IsosurfaceOverlay, Lighting, Plot3D, TextStyle,
    TransferFunction, TransferPoint, Volume, VolumeRenderOptions, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(14, [232, 238, 248, 255]);

    let n = 30_usize;
    let mut values = Vec::with_capacity(n * n * n);
    for iz in 0..n {
        for iy in 0..n {
            for ix in 0..n {
                let x = ix as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let y = iy as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let z = iz as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let core = (-((x - 0.28).powi(2) + y * y + z * z) * 7.0).exp();
                let shell = (-((x + 0.35).powi(2) + y * y + z * z) * 4.0).exp()
                    * (0.55 + 0.25 * (8.0 * y).sin());
                values.push((core + shell).clamp(0.0, 1.0));
            }
        }
    }
    let volume = Volume::new([n, n, n], values, [-1.0; 3], [2.0 / (n - 1) as f64; 3])?;

    let camera = Camera::orthographic(
        [3.2, 2.5, 4.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        1.65,
        0.1,
        30.0,
    )?;
    let lighting = Lighting::new([-0.45, 0.55, 0.8], 0.35, 0.65)?;
    let transfer = TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        },
        TransferPoint {
            scalar: 0.32,
            color: [66, 18, 112, 10],
        },
        TransferPoint {
            scalar: 0.62,
            color: [224, 74, 70, 95],
        },
        TransferPoint {
            scalar: 1.0,
            color: [255, 242, 188, 215],
        },
    ])?;
    let options = VolumeRenderOptions::new(transfer)
        .with_range(0.0, 1.0)?
        .with_step(0.015)?
        .with_lighting(lighting)
        .with_isosurface(IsosurfaceOverlay::new(0.56, [255, 226, 156, 190])?);
    let axes = Axes3D::new([-1.0; 3], [1.0; 3])?.with_labels(["x", "y", "z"]);
    let plot = Plot3D::new_volume(volume.clone(), 720, 540, camera)?
        .with_title("TRIT-VIZ DIRECT VOLUME RENDERING")
        .with_color_map(ColorMapPreset::Plasma.into())
        .with_volume(volume, options)
        .with_color_range(0.0, 1.0)?
        .with_colorbar(true)
        .with_axes(axes)
        .with_lighting(lighting)
        .with_legend_entry([255, 226, 156, 255], "iso 0.56 + DVR");

    let image = plot.render(&font, &style)?;
    println!("{}x{} volume preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }
    Ok(())
}
