use trit_viz::{
    AxisScale, BandSeries, BarSeries, Chart, ChartAnnotation, CurveSeries, Font, Image, Plot1D,
    SecondaryAxis, TextStyle,
};

fn fnv1a(image: &Image) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for byte in &image.rgba {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(0x0100_0000_01b3);
    }
    hash
}

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn color_pixels(image: &Image, color: [u8; 4]) -> usize {
    image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| **pixel == color)
        .count()
}

fn style() -> TextStyle {
    TextStyle::new(12, [235, 240, 248, 255])
}

#[test]
fn chart_constructors_validate_inputs() {
    let red = [255, 0, 0, 255];
    assert!(BarSeries::bars(vec![], vec![], 1.0, red).is_err());
    assert!(BarSeries::bars(vec![0.0], vec![1.0, 2.0], 1.0, red).is_err());
    assert!(BarSeries::bars(vec![0.0], vec![1.0], 0.0, red).is_err());
    assert!(BarSeries::bars(vec![0.0], vec![1.0], f64::NAN, red).is_err());
    assert!(BarSeries::bars(vec![f64::NAN], vec![1.0], 1.0, red).is_err());
    let bars = BarSeries::bars(vec![0.0], vec![1.0], 1.0, red).unwrap();
    assert!(bars.clone().with_baseline(f64::INFINITY).is_err());
    assert!(bars.with_baseline(-0.5).is_ok());

    assert!(BarSeries::histogram(&[], 4, red).is_err());
    assert!(BarSeries::histogram(&[1.0], 0, red).is_err());
    assert!(BarSeries::histogram(&[1.0, f64::NAN], 4, red).is_err());

    assert!(BandSeries::new(vec![0.0], vec![0.0], vec![1.0], red).is_err());
    assert!(BandSeries::new(vec![0.0, 1.0], vec![0.0], vec![1.0, 2.0], red).is_err());
    assert!(BandSeries::new(vec![0.0, 1.0], vec![2.0, 0.0], vec![1.0, 1.0], red).is_err());
    assert!(BandSeries::new(vec![0.0, 1.0], vec![0.0, 2.0], vec![1.0, 1.0], red).is_err());
    assert!(BandSeries::new(vec![0.0, 1.0], vec![0.0, f64::NAN], vec![1.0, 1.0], red).is_ok());

    assert!(SecondaryAxis::new("right").with_range(1.0, 1.0).is_err());
    assert!(
        SecondaryAxis::new("right")
            .with_scale(AxisScale::Log10)
            .with_range(0.0, 10.0)
            .is_err()
    );
    assert!(
        SecondaryAxis::new("right")
            .with_scale(AxisScale::Log10)
            .with_range(0.1, 10.0)
            .is_ok()
    );
    assert!(ChartAnnotation::new(f64::NAN, 0.0, "bad", red).is_err());
    let note = ChartAnnotation::new(0.0, 0.0, "ok", red).unwrap();
    assert!(note.clone().with_arrow(f64::INFINITY, 1.0).is_err());
    assert!(note.with_arrow(1.0, 2.0).is_ok());
}

#[test]
fn histogram_bins_are_even_and_counted() {
    let red = [255, 0, 0, 255];
    let histogram = BarSeries::histogram(&[0.0, 0.2, 0.4, 1.0, 1.8, 2.0], 2, red)
        .unwrap()
        .with_label("h");
    assert_eq!(histogram.centers, vec![0.5, 1.5]);
    assert_eq!(histogram.heights, vec![3.0, 3.0]);
    assert_eq!(histogram.width, 1.0);
    assert_eq!(histogram.baseline, 0.0);
    assert_eq!(histogram.label, "h");

    let flat = BarSeries::histogram(&[3.0, 3.0, 3.0], 3, red).unwrap();
    assert_eq!(flat.heights, vec![0.0, 3.0, 0.0]);
    assert_eq!(flat.width, 1.0 / 3.0);
    assert_eq!(flat.centers.len(), 3);
    assert!((flat.centers[0] - 8.0 / 3.0).abs() < 1e-12);
    assert!((flat.centers[2] - 10.0 / 3.0).abs() < 1e-12);

    let font = fixture_font();
    let chart = Chart::new(320, 220)
        .with_bars(histogram)
        .with_minor_ticks(true);
    let image = chart.render(&font, &style()).unwrap();
    assert_eq!((image.width, image.height), (320, 220));
    assert!(color_pixels(&image, red) > 500);
    let no_legend = Chart::new(320, 220)
        .with_bars(flat)
        .render(&font, &style())
        .unwrap();
    assert_eq!((no_legend.width, no_legend.height), (320, 220));
}

#[test]
fn renders_bars_bands_and_baselines() {
    let font = fixture_font();
    let style = style();
    let red = [255, 0, 0, 255];
    let bars = BarSeries::bars(vec![1.0, 2.0, 3.0], vec![1.0, 2.0, 0.5], 0.6, red)
        .unwrap()
        .with_label("bars");
    let band = BandSeries::new(
        vec![0.5, 1.5, 2.5, 3.5],
        vec![0.0, 0.5, 0.5, 0.0],
        vec![1.0, 1.5, 1.5, 1.0],
        [0, 200, 100, 128],
    )
    .unwrap()
    .with_label("band");
    let line = CurveSeries::line(vec![0.5, 3.5], vec![0.8, 0.8], [0, 120, 255, 255])
        .unwrap()
        .with_label("line");
    let base = Chart::from_plot(Plot1D::new(380, 260).with_legend(false))
        .with_bars(bars.clone())
        .with_band(band.clone())
        .with_series(line.clone());
    let image = base.render(&font, &style).unwrap();
    assert!(color_pixels(&image, red) > 200);

    let no_band = Chart::from_plot(Plot1D::new(380, 260).with_legend(false))
        .with_bars(bars.clone())
        .with_series(line.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&no_band));

    let scaled = bars.clone().with_baseline(0.5).unwrap();
    let shifted = Chart::from_plot(Plot1D::new(380, 260).with_legend(false))
        .with_bars(scaled)
        .with_band(band.clone())
        .with_series(line.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&shifted));

    let broken = BandSeries::new(
        vec![0.5, 1.5, 2.5, 3.5],
        vec![0.0, f64::NAN, 0.5, 0.0],
        vec![1.0, f64::NAN, 1.5, 1.0],
        [0, 200, 100, 128],
    )
    .unwrap();
    let broken_image = Chart::from_plot(Plot1D::new(380, 260).with_legend(false))
        .with_bars(bars)
        .with_band(broken)
        .with_series(line)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&broken_image));
}

#[test]
fn renders_secondary_axis_and_scales() {
    let font = fixture_font();
    let style = style();
    let primary = CurveSeries::line(
        vec![0.0, 1.0, 2.0, 3.0],
        vec![0.0, 1.0, 0.5, 1.2],
        [255, 60, 60, 255],
    )
    .unwrap();
    let secondary = SecondaryAxis::new("right").with_series(
        CurveSeries::line(
            vec![0.0, 1.0, 2.0, 3.0],
            vec![10.0, 400.0, 200.0, 900.0],
            [60, 160, 255, 255],
        )
        .unwrap(),
    );
    let chart = Chart::new(420, 280)
        .with_series(primary.clone())
        .with_secondary(secondary.clone())
        .with_minor_ticks(true);
    let image = chart.render(&font, &style).unwrap();
    assert!(color_pixels(&image, [255, 60, 60, 255]) > 20);
    assert!(color_pixels(&image, [60, 160, 255, 255]) > 20);

    let without = Chart::new(420, 280)
        .with_series(primary.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&without));

    let fixed = secondary.with_range(0.0, 2000.0).unwrap();
    let fixed_image = Chart::new(420, 280)
        .with_series(primary)
        .with_secondary(fixed)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&fixed_image));

    let log_secondary = SecondaryAxis::new("log right")
        .with_scale(AxisScale::Log10)
        .with_series(
            CurveSeries::line(
                vec![0.0, 1.0, 2.0, 3.0],
                vec![1.0, 10.0, 100.0, 1000.0],
                [60, 160, 255, 255],
            )
            .unwrap(),
        );
    let log_image = Chart::new(420, 280)
        .with_series(
            CurveSeries::line(
                vec![0.0, 1.0, 2.0, 3.0],
                vec![1.0, 2.0, 1.5, 2.2],
                [255, 60, 60, 255],
            )
            .unwrap(),
        )
        .with_secondary(log_secondary)
        .render(&font, &style)
        .unwrap();
    assert!(color_pixels(&log_image, [60, 160, 255, 255]) > 20);
}

#[test]
fn minor_ticks_change_axes_for_linear_and_log_scales() {
    let font = fixture_font();
    let style = style();
    let series = CurveSeries::line(
        vec![0.2, 1.0, 10.0, 100.0],
        vec![1.0, 10.0, 100.0, 1000.0],
        [120, 220, 140, 255],
    )
    .unwrap();
    let linear = Plot1D::new(380, 240)
        .with_series(series.clone())
        .with_x_range(0.0, 10.0)
        .unwrap();
    let without = Chart::from_plot(linear.clone())
        .render(&font, &style)
        .unwrap();
    let with = Chart::from_plot(linear)
        .with_minor_ticks(true)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&without), fnv1a(&with));

    let log = Plot1D::new(380, 240)
        .with_x_scale(AxisScale::Log10)
        .with_y_scale(AxisScale::Log10)
        .with_series(series)
        .with_legend(false);
    let log_without = Chart::from_plot(log.clone()).render(&font, &style).unwrap();
    let log_with = Chart::from_plot(log)
        .with_minor_ticks(true)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&log_without), fnv1a(&log_with));
}

#[test]
fn annotations_draw_text_and_arrow() {
    let font = fixture_font();
    let style = style();
    let series = CurveSeries::line(
        vec![0.0, 1.0, 2.0, 3.0],
        vec![0.0, 1.0, 0.2, 1.4],
        [120, 200, 255, 255],
    )
    .unwrap();
    let base = Chart::new(400, 260).with_series(series);
    let plain = base.render(&font, &style).unwrap();
    let note = ChartAnnotation::new(0.4, 1.4, "peak", [255, 0, 255, 255])
        .unwrap()
        .with_arrow(2.0, 0.2)
        .unwrap();
    let annotated = base
        .clone()
        .with_annotation(note)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&plain), fnv1a(&annotated));
    assert!(color_pixels(&annotated, [255, 0, 255, 255]) > 10);

    let moved = ChartAnnotation::new(0.4, 1.4, "peak", [255, 0, 255, 255])
        .unwrap()
        .with_arrow(1.0, 1.0)
        .unwrap();
    let moved_image = base.with_annotation(moved).render(&font, &style).unwrap();
    assert_ne!(fnv1a(&annotated), fnv1a(&moved_image));
}

#[test]
fn chart_render_errors_are_explicit() {
    let font = fixture_font();
    let style = style();
    let red = [255, 0, 0, 255];
    let line = || CurveSeries::line(vec![0.0, 1.0, 2.0], vec![1.0, 2.0, 1.0], red).unwrap();
    assert!(Chart::new(320, 200).render(&font, &style).is_err());
    assert!(
        Chart::from_plot(Plot1D::new(320, 200))
            .render(&font, &style)
            .is_err()
    );
    assert!(
        Chart::new(320, 200)
            .with_bars(BarSeries::bars(vec![1.0], vec![1.0], 0.5, red).unwrap())
            .render(&font, &TextStyle::new(0, [255, 255, 255, 255]))
            .is_err()
    );
    assert!(
        Chart::new(60, 40)
            .with_series(line())
            .with_annotation(ChartAnnotation::new(0.0, 0.0, "note", red).unwrap())
            .render(&font, &style)
            .is_err()
    );
    let log_y_bars = Chart::from_plot(Plot1D::new(320, 200).with_y_scale(AxisScale::Log10))
        .with_bars(BarSeries::bars(vec![1.0], vec![1.0], 0.5, red).unwrap());
    assert!(log_y_bars.render(&font, &style).is_err());
    let log_x_bars = Chart::from_plot(Plot1D::new(320, 200).with_x_scale(AxisScale::Log10))
        .with_bars(BarSeries::bars(vec![0.1], vec![1.0], 0.5, red).unwrap());
    assert!(log_x_bars.render(&font, &style).is_err());
    let empty_secondary = Chart::new(320, 200)
        .with_series(line())
        .with_secondary(SecondaryAxis::new("empty"));
    assert!(empty_secondary.render(&font, &style).is_err());
    let bad_log_secondary = SecondaryAxis::new("bad")
        .with_scale(AxisScale::Log10)
        .with_series(
            CurveSeries::line(vec![0.0, 1.0], vec![-1.0, 0.0], [255, 255, 255, 255]).unwrap(),
        );
    assert!(
        Chart::new(320, 200)
            .with_series(line())
            .with_secondary(bad_log_secondary)
            .render(&font, &style)
            .is_err()
    );
}
