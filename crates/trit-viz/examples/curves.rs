use trit_viz::{AxisScale, CurveSeries, Font, Plot1D, TextStyle, write_png};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(13, [232, 238, 248, 255]);

    let samples = 96;
    let x: Vec<f64> = (0..samples)
        .map(|index| index as f64 / (samples - 1) as f64 * 4.0 * std::f64::consts::PI)
        .collect();
    let y_sin: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let y_decay: Vec<f64> = x
        .iter()
        .map(|value| (-0.22 * value) * (1.2 * value).cos())
        .collect();
    let scatter_x: Vec<f64> = (0..18).map(|index| index as f64 * 0.68 + 0.3).collect();
    let scatter_y: Vec<f64> = scatter_x
        .iter()
        .map(|value| 0.72 * (value * 1.1).sin() + 0.18)
        .collect();
    let error_y: Vec<f64> = (0..scatter_x.len())
        .map(|index| 0.08 + 0.06 * (index % 3) as f64)
        .collect();

    let plot = Plot1D::new(720, 420)
        .with_title("TRIT-VIZ 1D CURVES")
        .with_labels("x (rad)", "amplitude")
        .with_background([14, 18, 26, 255])
        .with_series(
            CurveSeries::line(x.clone(), y_sin, [86, 180, 255, 255])?
                .with_label("sin(x)")
                .with_line_width(2),
        )
        .with_series(
            CurveSeries::line(x, y_decay, [255, 154, 72, 255])?
                .with_label("damped cos")
                .with_line_width(2)
                .with_markers(2),
        )
        .with_series(
            CurveSeries::scatter(scatter_x, scatter_y, [122, 226, 148, 255], 3)?
                .with_label("samples: err")
                .with_error_y(error_y)?,
        );

    let image = plot.render(&font, &style)?;
    println!("{}x{} curves preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }

    let log_plot = Plot1D::new(720, 360)
        .with_title("LOG10 SCALE")
        .with_labels("x", "decay")
        .with_x_scale(AxisScale::Linear)
        .with_y_scale(AxisScale::Log10)
        .with_series(
            CurveSeries::line(
                (0..80).map(|index| index as f64 / 10.0).collect::<Vec<_>>(),
                (0..80)
                    .map(|index| 10_f64.powf(-(index as f64) / 18.0))
                    .collect::<Vec<_>>(),
                [255, 110, 156, 255],
            )?
            .with_label("10^(-x/1.8)")
            .with_markers(2),
        );
    let log_image = log_plot.render(&font, &style)?;
    println!("{}x{} log preview", log_image.width, log_image.height);
    if let Some(path) = std::env::args().nth(2) {
        write_png(&path, &log_image)?;
        println!("wrote {path}");
    }
    Ok(())
}
