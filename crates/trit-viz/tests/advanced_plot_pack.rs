use trit_viz::{
    AxisScale, BandSeries, BarSeries, BoxSeries, Chart, ChartAnnotation, CurveSeries, Font,
    Heatmap, QuiverLayer, SecondaryAxis, StreamlineLayer, SvgElement, SvgScene, TextStyle,
    ViolinSeries, encode_svg, measure_text, write_svg,
};

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn count_color(image: &trit_viz::Image, color: [u8; 4]) -> usize {
    image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| **pixel == color)
        .count()
}

#[test]
fn heatmap_vector_layers_draw_and_validate() {
    let font = fixture_font();
    let style = TextStyle::new(12, [230, 236, 245, 255]);
    let rows = 12;
    let cols = 16;
    let data = vec![0.5; rows * cols];
    let base = Heatmap::new(320, 240, rows, cols, data.clone()).unwrap();
    let heatmap = base.clone();
    let base_image = heatmap.render(&font, &style).unwrap();
    assert_eq!(count_color(&base_image, [255, 0, 255, 255]), 0);

    let u = vec![1.0; rows * cols];
    let v = vec![0.0; rows * cols];
    let quiver = QuiverLayer::new(u.clone(), v.clone())
        .unwrap()
        .with_stride(2)
        .unwrap()
        .with_scale(0.45)
        .unwrap()
        .with_color([255, 0, 255, 255])
        .with_line_width(2);
    let quivered = heatmap
        .clone()
        .with_quiver(quiver)
        .render(&font, &style)
        .unwrap();
    assert!(count_color(&quivered, [255, 0, 255, 255]) > 20);

    let streamline = StreamlineLayer::new(u.clone(), v.clone(), vec![[1.0, 1.0], [2.0, 2.0]])
        .unwrap()
        .with_step(3.0)
        .unwrap()
        .with_max_steps(80)
        .unwrap()
        .with_color([0, 255, 0, 255]);
    let streamed = heatmap
        .with_streamlines(streamline)
        .render(&font, &style)
        .unwrap();
    assert!(count_color(&streamed, [0, 255, 0, 255]) > 10);

    assert!(QuiverLayer::new(vec![1.0], vec![1.0, 2.0]).is_err());
    assert!(
        QuiverLayer::new(vec![1.0], vec![1.0])
            .unwrap()
            .with_stride(0)
            .is_err()
    );
    assert!(
        QuiverLayer::new(vec![1.0], vec![1.0])
            .unwrap()
            .with_scale(f64::NAN)
            .is_err()
    );
    let bad_quiver = QuiverLayer::new(vec![0.0; 3], vec![0.0; 3]).unwrap();
    assert!(
        base.clone()
            .with_quiver(bad_quiver)
            .render(&font, &style)
            .is_err()
    );
    let bad_seed = StreamlineLayer::new(
        vec![0.0; rows * cols],
        vec![1.0; rows * cols],
        vec![[2.0, 99.0]],
    )
    .unwrap();
    assert!(
        base.clone()
            .with_streamlines(bad_seed)
            .render(&font, &style)
            .is_err()
    );
    assert!(StreamlineLayer::new(vec![1.0], vec![1.0], vec![]).is_err());
}

#[test]
fn chart_draws_box_and_violin_series() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let box_samples = vec![8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 40.0];
    let violin_samples = vec![1.0, 2.0, 2.0, 2.5, 3.0, 3.2, 4.0];
    let boxes = BoxSeries::new(
        vec![0.0],
        vec![box_samples.clone()],
        0.5,
        [250, 130, 60, 255],
    )
    .unwrap()
    .with_label("box")
    .with_outliers(true);
    let violins = ViolinSeries::new(
        vec![1.0],
        vec![violin_samples.clone()],
        0.6,
        [110, 170, 255, 255],
    )
    .unwrap()
    .with_label("violin")
    .with_density_points(48)
    .unwrap()
    .with_median(true);

    let chart = Chart::new(720, 420)
        .with_box(boxes.clone())
        .with_violin(violins.clone());
    let image = chart.render(&font, &style).unwrap();
    assert!(count_color(&image, [250, 130, 60, 255]) > 2500);
    assert!(count_color(&image, [110, 170, 255, 255]) > 1000);

    let no_outlier_chart = Chart::new(720, 420)
        .with_box(boxes.clone().with_outliers(false))
        .with_violin(violins.clone().with_median(false));
    let no_outlier_image = no_outlier_chart.render(&font, &style).unwrap();
    assert_ne!(image.rgba, no_outlier_image.rgba);

    assert!(BoxSeries::new(vec![0.0], vec![], 0.5, [1, 2, 3, 255]).is_err());
    assert!(BoxSeries::new(vec![0.0, 1.0], vec![vec![1.0]], 0.5, [1, 2, 3, 255]).is_err());
    assert!(BoxSeries::new(vec![0.0], vec![vec![f64::NAN]], 0.5, [1, 2, 3, 255]).is_err());
    assert!(BoxSeries::new(vec![0.0], vec![vec![1.0]], 0.0, [1, 2, 3, 255]).is_err());
    assert!(
        ViolinSeries::new(vec![0.0], vec![vec![1.0]], 0.5, [1, 2, 3, 255])
            .unwrap()
            .with_density_points(3)
            .is_err()
    );
    assert!(
        ViolinSeries::new(vec![0.0], vec![vec![1.0]], 0.5, [1, 2, 3, 255])
            .unwrap()
            .with_bandwidth_scale(0.0)
            .is_err()
    );

    let log_y = Chart::new(640, 360)
        .with_series(
            CurveSeries::line(vec![0.0, 1.0], vec![1.0, 2.0], [120, 200, 255, 255]).unwrap(),
        )
        .with_box(boxes.clone());
    let mut log_y = log_y;
    log_y.base.y_scale = AxisScale::Log10;
    assert!(log_y.render(&font, &style).is_ok() && log_y.to_svg(&font, &style).is_ok());

    let log_x = Chart::new(640, 360)
        .with_box(BoxSeries::new(vec![0.1], vec![vec![1.0, 2.0]], 0.5, [1, 2, 3, 255]).unwrap());
    let mut log_x = log_x;
    log_x.base.x_scale = AxisScale::Log10;
    assert!(log_x.render(&font, &style).is_err());
}

#[test]
fn svg_scene_encodes_primitives_alpha_and_text_outlines() {
    let font = fixture_font();
    let style = TextStyle::new(16, [255, 255, 255, 255]);
    let mut scene = SvgScene::new(160, 100).with_background([10, 20, 30, 255]);
    scene.push(SvgElement::Rect {
        x: 1.0,
        y: 2.0,
        width: 30.0,
        height: 20.0,
        fill: Some([255, 0, 0, 128]),
        stroke: Some([0, 0, 0, 255]),
        stroke_width: 1.0,
    });
    scene.push(SvgElement::Line {
        x1: 0.0,
        y1: 0.0,
        x2: 10.0,
        y2: 10.0,
        stroke: [0, 255, 0, 255],
        stroke_width: 2.0,
    });
    scene.push(SvgElement::Polyline {
        points: vec![[0.0, 0.0], [5.0, 5.0]],
        stroke: [0, 0, 255, 255],
        stroke_width: 1.0,
    });
    scene.push(SvgElement::Polygon {
        points: vec![[1.0, 1.0], [10.0, 1.0], [5.0, 8.0]],
        fill: Some([255, 255, 0, 255]),
        stroke: None,
        stroke_width: 0.0,
    });
    scene.push(SvgElement::Circle {
        cx: 20.0,
        cy: 20.0,
        r: 3.0,
        fill: Some([255, 0, 255, 255]),
        stroke: None,
        stroke_width: 0.0,
    });
    scene.push(SvgElement::Path {
        subpaths: vec![
            vec![[0.0, 0.0], [4.0, 0.0], [4.0, 4.0], [0.0, 0.0]],
            vec![[1.0, 1.0], [2.0, 1.0], [2.0, 2.0], [1.0, 1.0]],
        ],
        fill: Some([200, 200, 200, 255]),
        stroke: None,
        stroke_width: 0.0,
    });
    let metrics = scene.add_text(&font, 6, 40, &style, "A").unwrap();
    let measured = measure_text(&font, "A", &style);
    assert_eq!(metrics.width, measured.width);
    assert_eq!(metrics.lines, measured.lines);
    assert!(metrics.width > 0);

    let svg = encode_svg(&scene).unwrap();
    assert!(svg.starts_with("<svg xmlns=\"http://www.w3.org/2000/svg\""));
    assert!(svg.ends_with("</svg>\n"));
    assert!(svg.contains("<rect x=\"1\" y=\"2\" width=\"30\" height=\"20\""));
    assert!(svg.contains("fill-opacity=\"0.502\""));
    assert!(svg.contains("#ff0000"));
    assert!(svg.contains("#0a141e"));
    assert!(svg.contains("<line"));
    assert!(svg.contains("<polyline"));
    assert!(svg.contains("<polygon"));
    assert!(svg.contains("<circle"));
    assert!(svg.contains("fill-rule=\"nonzero\""));
    assert!(svg.contains("<path"));
    assert!(!svg.contains("NaN"));
    assert_eq!(svg, encode_svg(&scene).unwrap());

    assert!(encode_svg(&SvgScene::new(0, 10)).is_err());
    let mut bad = SvgScene::new(10, 10);
    bad.push(SvgElement::Line {
        x1: f64::NAN,
        y1: 0.0,
        x2: 1.0,
        y2: 1.0,
        stroke: [255, 255, 255, 255],
        stroke_width: 1.0,
    });
    assert!(encode_svg(&bad).is_err());
    let mut bad_rect = SvgScene::new(10, 10);
    bad_rect.push(SvgElement::Rect {
        x: 0.0,
        y: 0.0,
        width: -1.0,
        height: 1.0,
        fill: None,
        stroke: None,
        stroke_width: 0.0,
    });
    assert!(encode_svg(&bad_rect).is_err());

    let path = std::env::temp_dir().join(format!("trit-viz-svg-test-{}.svg", std::process::id()));
    write_svg(&path, &scene).unwrap();
    let written = std::fs::read_to_string(&path).unwrap();
    assert_eq!(written, svg);
    let _ = std::fs::remove_file(path);
}

#[test]
fn chart_svg_export_is_vector_and_matches_validation() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let x: Vec<f64> = (0..12).map(|index| index as f64).collect();
    let y: Vec<f64> = x.iter().map(|value| (value * 0.5).sin()).collect();
    let lower: Vec<f64> = y.iter().map(|value| value - 0.15).collect();
    let upper: Vec<f64> = y.iter().map(|value| value + 0.15).collect();
    let bars = BarSeries::bars(
        vec![1.0, 2.0, 3.0],
        vec![0.5, 0.8, 0.4],
        0.4,
        [90, 140, 220, 200],
    )
    .unwrap()
    .with_label("bars");
    let band = BandSeries::new(x.clone(), lower, upper, [80, 180, 120, 90])
        .unwrap()
        .with_label("band");
    let box_series = BoxSeries::new(
        vec![8.0],
        vec![vec![1.0, 2.0, 3.0, 4.0]],
        0.5,
        [240, 160, 80, 255],
    )
    .unwrap()
    .with_label("box");
    let violin = ViolinSeries::new(
        vec![10.0],
        vec![vec![1.0, 2.0, 2.0, 3.0, 4.0]],
        0.7,
        [160, 110, 240, 255],
    )
    .unwrap()
    .with_label("violin");
    let secondary = SecondaryAxis::new("right").with_series(
        CurveSeries::line(x.clone(), y.clone(), [120, 200, 255, 255])
            .unwrap()
            .with_label("sec"),
    );
    let annotation = ChartAnnotation::new(3.0, 0.5, "note", [250, 220, 120, 255])
        .unwrap()
        .with_arrow(5.0, 0.1)
        .unwrap();
    let chart = Chart::new(760, 480)
        .with_series(
            CurveSeries::line(x, y, [120, 200, 255, 255])
                .unwrap()
                .with_markers(3)
                .with_label("main"),
        )
        .with_bars(bars)
        .with_band(band)
        .with_box(box_series)
        .with_violin(violin)
        .with_secondary(secondary)
        .with_annotation(annotation)
        .with_minor_ticks(true);
    let mut chart = chart;
    chart.base.title = "Vector Export".into();
    chart.base.x_label = "x".into();
    chart.base.y_label = "y".into();

    let scene = chart.to_svg(&font, &style).unwrap();
    assert_eq!(scene.width, 760);
    assert_eq!(scene.height, 480);
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Rect { .. }))
    );
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Line { .. }))
    );
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Circle { .. }))
    );
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Polygon { .. }))
    );
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Path { .. }))
    );
    let svg = encode_svg(&scene).unwrap();
    assert!(svg.contains("<path"));
    assert!(svg.contains("<rect"));
    assert!(svg.contains("<line"));
    assert!(svg.contains("<circle"));
    assert!(svg.contains("<polygon"));
    assert!(!svg.contains("<image"));
    assert!(!svg.contains("NaN"));
    assert!(!svg.contains("inf"));
    assert_eq!(
        svg,
        encode_svg(&chart.to_svg(&font, &style).unwrap()).unwrap()
    );

    assert!(Chart::new(640, 360).to_svg(&font, &style).is_err());
    let mut zero_style = style;
    zero_style.size = 0;
    assert!(chart.to_svg(&font, &zero_style).is_err());
}
