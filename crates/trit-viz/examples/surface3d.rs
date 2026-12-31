use trit_viz::{
    Camera, ColorMapPreset, Font, Lighting, Plot3D, Scene3D, Surface3D, TextStyle, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(13, [232, 238, 248, 255]);
    let camera = Camera::orthographic(
        [5.2, 4.6, 6.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        4.2,
        0.1,
        40.0,
    )?;
    let surface = Surface3D::from_fn((-3.0, 3.0), (-3.0, 3.0), 61, 61, |x, y| {
        let radius = (x * x + y * y).sqrt();
        let sinc = if radius.abs() < 1e-9 {
            1.0
        } else {
            (2.2 * radius).sin() / (2.2 * radius)
        };
        1.4 * sinc * (-0.08 * radius * radius).exp()
    })?
    .with_color_map(ColorMapPreset::Turbo.into());
    let scene = Scene3D::new(720, 560, camera)?;
    let plot = Plot3D::new(scene)?
        .with_title("TRIT-VIZ SURFACE3D")
        .with_surface(surface)?
        .with_auto_axes(["X", "height", "Z"])?
        .with_colorbar(true)
        .with_lighting(Lighting::new([-0.4, 0.7, 0.6], 0.3, 0.72)?)
        .with_legend_entry([255, 190, 90, 255], "sinc surface");
    let image = plot.render(&font, &style)?;
    println!("{}x{} surface3d preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }
    Ok(())
}
