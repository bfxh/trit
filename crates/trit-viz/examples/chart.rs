use trit_viz::{
    AxisScale, BandSeries, BarSeries, Chart, ChartAnnotation, CurveSeries, Font, Plot1D,
    SecondaryAxis, TextStyle, write_png,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(13, [232, 238, 248, 255]);

    let samples = 120;
    let x: Vec<f64> = (0..samples)
        .map(|index| index as f64 / (samples - 1) as f64 * 2.0 * std::f64::consts::PI)
        .collect();
    let y: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let lower: Vec<f64> = y.iter().map(|value| value - 0.22).collect();
    let upper: Vec<f64> = y.iter().map(|value| value + 0.22).collect();
    let response: Vec<f64> = x
        .iter()
        .map(|value| 40.0 + 30.0 * (2.0 * value).cos() + 8.0 * value)
        .collect();

    let base = Plot1D::new(820, 500)
        .with_title("TRIT-VIZ PUBLICATION CHART")
        .with_labels("phase (rad)", "signal")
        .with_background([14, 18, 26, 255])
        .with_series(
            CurveSeries::line(x.clone(), y, [86, 180, 255, 255])?
                .with_label("sin(x)")
                .with_line_width(2),
        );
    let chart = Chart::from_plot(base)
        .with_band(
            BandSeries::new(x.clone(), lower, upper, [0, 190, 160, 72])?.with_label("±0.22 band"),
        )
        .with_secondary(
            SecondaryAxis::new("response")
                .with_scale(AxisScale::Linear)
                .with_series(
                    CurveSeries::line(x, response, [255, 154, 72, 255])?
                        .with_label("response")
                        .with_line_width(2)
                        .with_markers(2),
                ),
        )
        .with_annotation(
            ChartAnnotation::new(0.35, 1.42, "peak", [255, 110, 156, 255])?
                .with_arrow(std::f64::consts::FRAC_PI_2, 1.0)?,
        )
        .with_annotation(ChartAnnotation::new(
            4.2,
            -1.42,
            "trough",
            [255, 110, 156, 255],
        )?)
        .with_minor_ticks(true);
    let image = chart.render(&font, &style)?;
    println!("{}x{} chart preview", image.width, image.height);
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }

    let mut state = 0x1234_5678_u64;
    let mut next = || {
        state = state
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        (state >> 11) as f64 / (1_u64 << 53) as f64
    };
    let mut histogram_samples = Vec::with_capacity(400);
    for _ in 0..200 {
        let u1 = next().max(1e-12);
        let u2 = next();
        let radius = (-2.0 * u1.ln()).sqrt();
        let angle = 2.0 * std::f64::consts::PI * u2;
        histogram_samples.push(radius * angle.cos());
        histogram_samples.push(radius * angle.sin());
    }
    let histogram =
        BarSeries::histogram(&histogram_samples, 22, [255, 196, 92, 220])?.with_label("samples");
    let histogram_chart = Chart::from_plot(
        Plot1D::new(820, 440)
            .with_title("HISTOGRAM")
            .with_labels("value", "count")
            .with_background([14, 18, 26, 255]),
    )
    .with_bars(histogram)
    .with_annotation(
        ChartAnnotation::new(-2.4, 32.0, "left tail", [255, 110, 156, 255])?
            .with_arrow(-1.8, 8.0)?,
    )
    .with_minor_ticks(true);
    let histogram_image = histogram_chart.render(&font, &style)?;
    println!(
        "{}x{} histogram preview",
        histogram_image.width, histogram_image.height
    );
    if let Some(path) = std::env::args().nth(2) {
        write_png(&path, &histogram_image)?;
        println!("wrote {path}");
    }
    Ok(())
}
