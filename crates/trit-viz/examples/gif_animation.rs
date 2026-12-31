use trit_viz::{ColorMapPreset, Font, Heatmap, TextStyle, encode_gif, write_gif};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(13, [232, 238, 248, 255]);
    let rows = 120;
    let cols = 160;
    let frame_count = 24;
    let tau = std::f64::consts::TAU;
    let mut frames = Vec::with_capacity(frame_count);
    for frame in 0..frame_count {
        let phase = frame as f64 / frame_count as f64 * tau;
        let mut data = Vec::with_capacity(rows * cols);
        for row in 0..rows {
            let y = row as f64 / (rows - 1) as f64 * tau;
            for col in 0..cols {
                let x = col as f64 / (cols - 1) as f64 * tau;
                let value = 0.75 * (x - phase).sin() * (0.5 * y).cos()
                    + 0.35 * (2.0 * x + phase).sin() * y.sin();
                data.push(value);
            }
        }
        let heatmap = Heatmap::new(420, 320, rows, cols, data)?
            .with_title("TRAVELING WAVE")
            .with_labels("x", "y")
            .with_color_map(ColorMapPreset::Plasma)
            .with_range(-1.1, 1.1)?
            .with_extent(0.0, tau, 0.0, tau)?
            .with_colorbar(false);
        frames.push(heatmap.render(&font, &style)?);
    }
    let bytes = encode_gif(&frames, 6)?;
    println!(
        "{} frames, {}x{}, {} bytes",
        frames.len(),
        frames[0].width,
        frames[0].height,
        bytes.len()
    );
    if let Some(path) = std::env::args().nth(1) {
        write_gif(&path, &frames, 6)?;
        println!("wrote {path}");
    }
    Ok(())
}
