use trit_viz::{
    Camera, ColorMapPreset, Font, Lighting, Plot3D, Scene3D, SlicePlane, TextStyle, Volume,
    VolumeRenderOptions, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(14, [232, 238, 248, 255]);

    let n = 32_usize;
    let mut values = Vec::with_capacity(n * n * n);
    for iz in 0..n {
        for iy in 0..n {
            for ix in 0..n {
                let x = ix as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let y = iy as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let z = iz as f64 / (n - 1) as f64 * 2.0 - 1.0;
                let core =
                    (-((x - 0.3).powi(2) + (y + 0.1).powi(2) + (z - 0.05).powi(2)) * 8.0).exp();
                let lobe = (-((x + 0.35).powi(2) + (y - 0.15).powi(2) + (z + 0.25).powi(2)) * 10.0)
                    .exp()
                    * (0.7 + 0.3 * (5.0 * y).sin());
                values.push((core + 0.7 * lobe).clamp(0.0, 1.0));
            }
        }
    }
    let volume = Volume::new([n, n, n], values, [-1.0; 3], [2.0 / (n - 1) as f64; 3])?;

    let camera = Camera::orthographic(
        [3.4, 2.6, 4.2],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        1.9,
        0.1,
        30.0,
    )?;
    let scene = Scene3D::new(760, 560, camera)?;
    let lighting = Lighting::new([-0.45, 0.55, 0.8], 0.55, 0.45)?;
    let plane = SlicePlane::new([0.05, 0.0, 0.0], [0.62, 0.28, 0.73])?;
    let plot = Plot3D::new(scene)?
        .with_volume(volume, VolumeRenderOptions::default())
        .with_volume_rendering(false)
        .with_color_map(ColorMapPreset::Turbo.into())
        .with_color_range(0.0, 1.0)?
        .with_lighting(lighting)
        .with_slice_plane(plane)?
        .with_auto_axes(["x", "y", "z"])?
        .with_title("TRIT-VIZ OBLIQUE VOLUME SLICE")
        .with_legend_entry([255, 198, 92, 255], "oblique slice");

    let image = plot.render(&font, &style)?;
    println!("{}x{} slice plane preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }
    Ok(())
}
