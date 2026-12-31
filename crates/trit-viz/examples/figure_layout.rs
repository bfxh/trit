use trit_viz::{
    ColorMapPreset, CurveSeries, Figure, FigureCell, FigurePanel, Font, Heatmap, Plot1D, TextStyle,
    write_png,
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
            data.push(a - b);
        }
    }
    let field = Heatmap::new(640, 460, rows, cols, data)?
        .with_title("FIELD")
        .with_labels("x", "y")
        .with_color_map(ColorMapPreset::Plasma)
        .with_extent(-1.0, 1.0, -1.0, 1.0)?
        .with_colorbar(true);

    let strip_rows = 24;
    let strip_cols = 96;
    let mut strip = Vec::with_capacity(strip_rows * strip_cols);
    for row in 0..strip_rows {
        for col in 0..strip_cols {
            let x = col as f64 / (strip_cols - 1) as f64 * 8.0 * std::f64::consts::PI;
            let y = row as f64 / (strip_rows - 1) as f64 * std::f64::consts::PI;
            strip.push((x + 0.5 * y).sin() * (-0.08 * x).exp());
        }
    }
    let residual = Heatmap::new(960, 180, strip_rows, strip_cols, strip)?
        .with_title("RESIDUAL STRIP")
        .with_labels("x", "phase")
        .with_color_map(ColorMapPreset::Viridis)
        .with_colorbar(false);

    let x: Vec<f64> = (0..72)
        .map(|index| index as f64 / 71.0 * 4.0 * std::f64::consts::PI)
        .collect();
    let y: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let sine = Plot1D::new(320, 260)
        .with_title("SIN")
        .with_labels("x", "sin(x)")
        .with_series(CurveSeries::line(x.clone(), y, [86, 180, 255, 255])?);
    let damped: Vec<f64> = x
        .iter()
        .map(|value| (-0.18 * value).exp() * value.cos())
        .collect();
    let cosine = Plot1D::new(320, 220)
        .with_title("DAMPED COS")
        .with_labels("x", "amplitude")
        .with_series(CurveSeries::line(x, damped, [255, 176, 86, 255])?);

    let figure = Figure::new(1100, 760, 3, 3)?
        .with_title("TRIT-VIZ UNEQUAL FIGURE LAYOUT")
        .with_background([18, 22, 30, 255])
        .with_gap(14)
        .with_col_weights([1.5, 1.0, 1.0])?
        .with_row_weights([1.4, 1.0, 0.75])?
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(field).with_label("(a)"), 0, 0).with_span(2, 2)?,
        )
        .with_cell(FigureCell::new(
            FigurePanel::curve(sine).with_label("(b)"),
            0,
            2,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::curve(cosine).with_label("(c)"),
            1,
            2,
        ))
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(residual).with_label("(d)"), 2, 0)
                .with_span(1, 3)?,
        );
    let image = figure.render(&font, &style)?;
    println!("{}x{} figure layout preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }
    Ok(())
}
