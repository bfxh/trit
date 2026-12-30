use trit_viz::{
    ColorMapPreset, CurveSeries, Figure, FigurePanel, Font, Heatmap, Plot1D, TextStyle, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(13, [232, 238, 248, 255]);

    let rows = 40;
    let cols = 56;
    let mut data = Vec::with_capacity(rows * cols);
    for row in 0..rows {
        for col in 0..cols {
            let x = (col as f64 / (cols - 1) as f64 - 0.5) * 2.0;
            let y = (row as f64 / (rows - 1) as f64 - 0.5) * 2.0;
            let a = (-((x - 0.45).powi(2) + (y - 0.25).powi(2)) * 4.5).exp();
            let b = 0.65 * (-((x + 0.55).powi(2) + (y + 0.35).powi(2)) * 7.0).exp();
            let ripple = 0.12 * (6.0 * x).sin() * (5.0 * y).cos();
            data.push(a - b + ripple);
        }
    }
    let heatmap = Heatmap::new(640, 460, rows, cols, data)?
        .with_title("TRIT-VIZ 2D HEATMAP")
        .with_labels("x (normalized)", "y (normalized)")
        .with_color_map(ColorMapPreset::Plasma)
        .with_extent(-1.0, 1.0, -1.0, 1.0)?
        .with_colorbar(true);
    let image = heatmap.render(&font, &style)?;
    println!("{}x{} heatmap preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }

    let x: Vec<f64> = (0..48)
        .map(|index| index as f64 / 47.0 * 4.0 * std::f64::consts::PI)
        .collect();
    let y: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let curve = Plot1D::new(320, 240)
        .with_title("1D SLICE")
        .with_labels("x", "sin(x)")
        .with_series(CurveSeries::line(x, y, [86, 180, 255, 255])?);
    let figure = Figure::new(960, 420, 1, 2)?
        .with_title("TRIT-VIZ MULTI-PANEL FIGURE")
        .with_gap(14)
        .with_panel(FigurePanel::curve(curve).with_label("(a)"))
        .with_panel(FigurePanel::heatmap(heatmap.with_title("FIELD")).with_label("(b)"));
    let figure_image = figure.render(&font, &style)?;
    println!(
        "{}x{} figure preview",
        figure_image.width, figure_image.height
    );
    if let Some(path) = std::env::args().nth(2) {
        write_png(&path, &figure_image)?;
        println!("wrote {path}");
    }
    Ok(())
}
