use trit_viz::{
    AxisScale, BoxSeries, Camera, Chart, ContourLayer, ContourSeries, CurveSeries,
    DistributionOrientation, ErrorBandSeries, Figure, FigureCell, FigurePanel, Font, Heatmap,
    Plot1D, Plot3D, QuiverLayer, Scene3D, StepSeries, StepStyle, StreamlineLayer, SvgElement,
    TextStyle, ViolinSeries, encode_svg,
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

fn wave_plot() -> Plot1D {
    let x = vec![0.0, 1.0, 2.0, 3.0, 4.0];
    let y = vec![0.0, 1.0, 0.2, 0.8, -0.4];
    let series = CurveSeries::line(x, y, [120, 200, 255, 255])
        .unwrap()
        .with_label("wave")
        .with_markers(3)
        .with_error_x(vec![0.1; 5])
        .unwrap()
        .with_error_y(vec![0.15; 5])
        .unwrap();
    Plot1D::new(640, 400)
        .with_title("Wave")
        .with_labels("x", "y")
        .with_series(series)
}

#[test]
fn plot1d_svg_export_is_vector_and_validates() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let plot = wave_plot();
    assert!(plot.render(&font, &style).is_ok());

    let scene = plot.to_svg(&font, &style).unwrap();
    assert_eq!(scene.width, 640);
    assert_eq!(scene.height, 400);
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
            .any(|element| matches!(element, SvgElement::Path { .. }))
    );
    let svg = encode_svg(&scene).unwrap();
    assert!(svg.contains("<line"));
    assert!(svg.contains("<circle"));
    assert!(svg.contains("<path"));
    assert!(!svg.contains("<image"));
    assert!(!svg.contains("NaN"));
    assert!(!svg.contains("inf"));
    assert_eq!(
        svg,
        encode_svg(&plot.to_svg(&font, &style).unwrap()).unwrap()
    );

    assert!(Plot1D::new(640, 400).to_svg(&font, &style).is_err());
    let mut zero = style;
    zero.size = 0;
    assert!(plot.to_svg(&font, &zero).is_err());
    let mut empty_plot = wave_plot();
    let series = empty_plot.series.remove(0);
    assert!(
        Plot1D::new(0, 400)
            .with_series(series)
            .to_svg(&font, &style)
            .is_err()
    );
    let mut log_plot = wave_plot();
    log_plot.y_scale = AxisScale::Log10;
    assert!(log_plot.to_svg(&font, &style).is_ok());
    let mut invalid = wave_plot();
    invalid.series[0].error_y = vec![0.1];
    assert!(invalid.to_svg(&font, &style).is_err());
}

fn gradient_heatmap() -> Heatmap {
    let rows = 10;
    let cols = 12;
    let data: Vec<f64> = (0..rows)
        .flat_map(|row| {
            (0..cols)
                .map(move |col| (col as f64) / ((cols - 1) as f64) * 0.8 + 0.1 * (row % 2) as f64)
        })
        .collect();
    Heatmap::new(420, 320, rows, cols, data)
        .unwrap()
        .with_title("Field")
        .with_labels("x", "y")
}

#[test]
fn heatmap_svg_and_contour_layer_are_vector() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let base = gradient_heatmap();
    let base_image = base.render(&font, &style).unwrap();
    let contour = ContourLayer::new(vec![0.25, 0.5, 0.75], [255, 0, 255, 255])
        .unwrap()
        .with_line_width(2);
    let with_contours = base.clone().with_contour(contour);
    let contour_image = with_contours.render(&font, &style).unwrap();
    assert!(count_color(&contour_image, [255, 0, 255, 255]) > 20);
    assert_ne!(base_image.rgba, contour_image.rgba);

    let rows = base.rows;
    let cols = base.cols;
    let quiver = QuiverLayer::new(vec![1.0; rows * cols], vec![0.0; rows * cols])
        .unwrap()
        .with_stride(3)
        .unwrap()
        .with_color([0, 255, 0, 255]);
    let streamline = StreamlineLayer::new(
        vec![0.0; rows * cols],
        vec![1.0; rows * cols],
        vec![[2.0, 2.0]],
    )
    .unwrap()
    .with_max_steps(10)
    .unwrap()
    .with_color([0, 200, 255, 255]);
    let layered = with_contours
        .with_quiver(quiver)
        .with_streamlines(streamline);
    let scene = layered.to_svg(&font, &style).unwrap();
    assert_eq!(scene.width, 420);
    assert_eq!(scene.height, 320);
    let rects = scene
        .elements
        .iter()
        .filter(|element| matches!(element, SvgElement::Rect { .. }))
        .count();
    assert!(rects >= rows * cols);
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
            .any(|element| matches!(element, SvgElement::Path { .. }))
    );
    let svg = encode_svg(&scene).unwrap();
    assert!(svg.contains("<rect"));
    assert!(svg.contains("<line"));
    assert!(svg.contains("<path"));
    assert!(!svg.contains("<image"));
    assert!(!svg.contains("NaN"));
    assert!(!svg.contains("inf"));
    assert_eq!(
        svg,
        encode_svg(&layered.to_svg(&font, &style).unwrap()).unwrap()
    );

    assert!(ContourLayer::new(vec![], [255, 0, 255, 255]).is_err());
    assert!(ContourLayer::new(vec![f64::NAN], [255, 0, 255, 255]).is_err());
    assert!(
        base.clone()
            .with_contours(vec![f64::NAN], [1, 2, 3, 255])
            .is_err()
    );
    let mut zero_width = base.clone();
    zero_width.width = 0;
    assert!(zero_width.to_svg(&font, &style).is_err());
    let mut zero = style;
    zero.size = 0;
    assert!(base.to_svg(&font, &zero).is_err());
}

#[test]
fn figure_svg_keeps_panels_vector_and_rejects_plot3d() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let curve = wave_plot();
    let heat = gradient_heatmap();
    let figure = Figure::new(900, 560, 2, 2)
        .unwrap()
        .with_title("Panels")
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(heat.clone()).with_label("(a)"), 0, 0)
                .with_span(2, 1)
                .unwrap(),
        )
        .with_cell(FigureCell::new(
            FigurePanel::curve(curve.clone()).with_label("(b)"),
            0,
            1,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::curve(curve.clone()).with_label("(c)"),
            1,
            1,
        ));
    assert!(figure.render(&font, &style).is_ok());

    let scene = figure.to_svg(&font, &style).unwrap();
    assert_eq!(scene.width, 900);
    assert_eq!(scene.height, 560);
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
            .any(|element| matches!(element, SvgElement::Path { .. }))
    );
    let svg = encode_svg(&scene).unwrap();
    assert!(svg.contains("<rect"));
    assert!(svg.contains("<line"));
    assert!(svg.contains("<circle"));
    assert!(svg.contains("<path"));
    assert!(!svg.contains("<image"));
    assert!(!svg.contains("NaN"));
    assert_eq!(
        svg,
        encode_svg(&figure.to_svg(&font, &style).unwrap()).unwrap()
    );

    let empty = Figure::new(640, 420, 1, 1).unwrap();
    assert!(empty.to_svg(&font, &style).is_err());
    let mut zero = style;
    zero.size = 0;
    assert!(figure.to_svg(&font, &zero).is_err());

    let camera = Camera::orthographic(
        [3.0, 3.0, 4.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        2.0,
        0.1,
        20.0,
    )
    .unwrap();
    let plot3d = Plot3D::new(Scene3D::new(200, 180, camera).unwrap()).unwrap();
    let with_3d = Figure::new(640, 420, 1, 1)
        .unwrap()
        .with_cell(FigureCell::new(
            FigurePanel {
                label: "(d)".into(),
                content: trit_viz::PanelContent::Plot3D(Box::new(plot3d)),
            },
            0,
            0,
        ));
    let error = with_3d.to_svg(&font, &style).unwrap_err();
    assert!(error.to_string().contains("curve and heatmap"));
}

#[test]
fn distribution_orientation_log_axes_and_points() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let samples = vec![10.0, 11.0, 12.0, 13.0, 14.0, 15.0];
    let box_color = [250, 130, 60, 255];
    let violin_color = [110, 170, 255, 255];
    let vertical_chart = Chart::new(720, 420)
        .with_box(BoxSeries::new(vec![0.0], vec![samples.clone()], 0.6, box_color).unwrap())
        .with_violin(
            ViolinSeries::new(
                vec![1.0],
                vec![vec![1.0, 2.0, 2.5, 3.0, 4.0]],
                0.6,
                violin_color,
            )
            .unwrap()
            .with_median(true),
        );
    let vertical_image = vertical_chart.render(&font, &style).unwrap();
    assert!(count_color(&vertical_image, box_color) > 1000);
    assert!(count_color(&vertical_image, violin_color) > 1000);

    let horizontal_chart = Chart::new(720, 420)
        .with_box(
            BoxSeries::new(vec![0.0], vec![samples.clone()], 0.6, box_color)
                .unwrap()
                .with_orientation(DistributionOrientation::Horizontal),
        )
        .with_violin(
            ViolinSeries::new(
                vec![1.0],
                vec![vec![1.0, 2.0, 2.5, 3.0, 4.0]],
                0.6,
                violin_color,
            )
            .unwrap()
            .with_orientation(DistributionOrientation::Horizontal)
            .with_median(true),
        );
    let horizontal_image = horizontal_chart.render(&font, &style).unwrap();
    assert!(count_color(&horizontal_image, box_color) > 1000);
    assert!(count_color(&horizontal_image, violin_color) > 1000);
    assert_ne!(vertical_image.rgba, horizontal_image.rgba);
    assert!(horizontal_chart.to_svg(&font, &style).is_ok());

    let plain_box = BoxSeries::new(vec![0.0], vec![samples.clone()], 0.6, box_color).unwrap();
    let plain_image = Chart::new(720, 420)
        .with_box(plain_box.clone())
        .render(&font, &style)
        .unwrap();
    let points_box = plain_box.clone().with_points(3);
    let points_chart = Chart::new(720, 420).with_box(points_box.clone());
    let points_image = points_chart.render(&font, &style).unwrap();
    assert_ne!(plain_image.rgba, points_image.rgba);
    assert!(points_chart.to_svg(&font, &style).is_ok());

    let log_y_box =
        BoxSeries::new(vec![0.0], vec![vec![1.0, 2.0, 4.0, 8.0]], 0.5, box_color).unwrap();
    let mut log_y = Chart::new(640, 360).with_box(log_y_box.clone());
    log_y.base.y_scale = AxisScale::Log10;
    assert!(log_y.render(&font, &style).is_ok());
    assert!(log_y.to_svg(&font, &style).is_ok());
    let mut bad_log_y = Chart::new(640, 360)
        .with_box(BoxSeries::new(vec![0.0], vec![vec![0.0, 2.0, 4.0]], 0.5, box_color).unwrap());
    bad_log_y.base.y_scale = AxisScale::Log10;
    assert!(bad_log_y.render(&font, &style).is_err());
    assert!(bad_log_y.to_svg(&font, &style).is_err());
    let mut bad_log_violin = Chart::new(640, 360).with_violin(
        ViolinSeries::new(vec![0.0], vec![vec![-1.0, 2.0, 4.0]], 0.5, violin_color).unwrap(),
    );
    bad_log_violin.base.y_scale = AxisScale::Log10;
    assert!(bad_log_violin.render(&font, &style).is_err());

    let mut log_x = Chart::new(640, 360)
        .with_box(log_y_box.with_orientation(DistributionOrientation::Horizontal));
    log_x.base.x_scale = AxisScale::Log10;
    assert!(log_x.render(&font, &style).is_ok());
    assert!(log_x.to_svg(&font, &style).is_ok());
    let mut bad_log_x = Chart::new(640, 360).with_box(
        BoxSeries::new(vec![0.0], vec![vec![0.0, 2.0]], 0.5, box_color)
            .unwrap()
            .with_orientation(DistributionOrientation::Horizontal),
    );
    bad_log_x.base.x_scale = AxisScale::Log10;
    assert!(bad_log_x.render(&font, &style).is_err());
    let mut bad_horizontal_category = Chart::new(640, 360).with_box(
        BoxSeries::new(vec![0.0], vec![vec![1.0, 2.0]], 0.6, box_color)
            .unwrap()
            .with_orientation(DistributionOrientation::Horizontal),
    );
    bad_horizontal_category.base.y_scale = AxisScale::Log10;
    assert!(bad_horizontal_category.render(&font, &style).is_err());
}

fn contour_grid_series() -> ContourSeries {
    let x = vec![2.0, 3.0, 4.0, 5.0];
    let y = vec![1.0, 2.0, 3.0, 4.0];
    let values: Vec<f64> = y
        .iter()
        .flat_map(|row| x.iter().map(move |col| col + row))
        .collect();
    ContourSeries::new(x, y, values, vec![5.0, 6.5, 8.0], [255, 0, 255, 255])
        .unwrap()
        .with_line_width(2)
        .with_label("iso")
}

#[test]
fn chart_overlay_layers_render_and_svg() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let contour = contour_grid_series();
    let band = ErrorBandSeries::new(
        vec![2.0, 3.0, 4.0, 5.0],
        vec![5.5, 6.2, 6.8, 7.4],
        vec![0.4, 0.4, 0.4, 0.4],
        [0, 255, 255, 255],
    )
    .unwrap()
    .with_label("band");
    let steps = StepSeries::new(
        vec![2.0, 3.0, 4.0, 5.0],
        vec![1.0, 1.2, 2.0, 2.2],
        [255, 140, 0, 255],
    )
    .unwrap()
    .with_style(StepStyle::Pre)
    .with_markers(3)
    .with_line_width(3)
    .with_label("steps");

    let chart = Chart::new(720, 420)
        .with_contour(contour.clone())
        .with_error_band(band.clone())
        .with_step(steps.clone());
    assert_eq!(chart.contours().len(), 1);
    assert_eq!(chart.error_bands().len(), 1);
    assert_eq!(chart.steps().len(), 1);
    let image = chart.render(&font, &style).unwrap();
    assert!(count_color(&image, [255, 0, 255, 255]) > 20);
    assert!(count_color(&image, [0, 255, 255, 255]) > 100);
    assert!(count_color(&image, [255, 140, 0, 255]) > 20);

    let without_contour = Chart::new(720, 420)
        .with_error_band(band.clone())
        .with_step(steps.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(image.rgba, without_contour.rgba);
    let without_band = Chart::new(720, 420)
        .with_contour(contour.clone())
        .with_step(steps.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(image.rgba, without_band.rgba);
    let without_steps = Chart::new(720, 420)
        .with_contour(contour)
        .with_error_band(band)
        .render(&font, &style)
        .unwrap();
    assert_ne!(image.rgba, without_steps.rgba);

    let scene = chart.to_svg(&font, &style).unwrap();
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
            .any(|element| matches!(element, SvgElement::Circle { .. }))
    );
    assert!(
        scene
            .elements
            .iter()
            .any(|element| matches!(element, SvgElement::Line { .. }))
    );
    let svg = encode_svg(&scene).unwrap();
    assert!(svg.contains("<polygon"));
    assert!(svg.contains("<circle"));
    assert!(svg.contains("<line"));
    assert!(!svg.contains("<image"));
    assert!(!svg.contains("NaN"));
    assert_eq!(
        svg,
        encode_svg(&chart.to_svg(&font, &style).unwrap()).unwrap()
    );

    for style_kind in [StepStyle::Pre, StepStyle::Post, StepStyle::Mid] {
        let variant = steps.clone().with_style(style_kind);
        let image_variant = Chart::new(320, 240)
            .with_step(variant)
            .render(&font, &style)
            .unwrap();
        assert_eq!(image_variant.width, 320);
    }
    let broken_steps = StepSeries::new(
        vec![1.0, f64::NAN, 3.0, 4.0],
        vec![1.0, 2.0, f64::NAN, 1.5],
        [10, 200, 10, 255],
    )
    .unwrap();
    assert!(
        Chart::new(320, 240)
            .with_step(broken_steps)
            .render(&font, &style)
            .is_ok()
    );

    assert!(StepSeries::new(vec![0.0], vec![1.0], [1, 2, 3, 255]).is_err());
    assert!(StepSeries::new(vec![0.0, 1.0], vec![1.0], [1, 2, 3, 255]).is_err());
    assert!(
        ErrorBandSeries::new(vec![0.0, 1.0], vec![1.0, 2.0], vec![1.0], [1, 2, 3, 255]).is_err()
    );
    assert!(
        ErrorBandSeries::new(
            vec![0.0, 1.0],
            vec![1.0, 2.0],
            vec![1.0, -0.1],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ErrorBandSeries::new(
            vec![0.0, 1.0],
            vec![1.0, 2.0],
            vec![1.0, f64::NAN],
            [1, 2, 3, 255]
        )
        .is_err()
    );

    let mut bad_log_band = Chart::new(640, 360).with_error_band(
        ErrorBandSeries::new(
            vec![1.0, 2.0],
            vec![0.5, 1.0],
            vec![0.6, 0.1],
            [0, 200, 200, 255],
        )
        .unwrap(),
    );
    bad_log_band.base.y_scale = AxisScale::Log10;
    assert!(bad_log_band.render(&font, &style).is_err());
    assert!(bad_log_band.to_svg(&font, &style).is_err());
    let mut ok_log_band = Chart::new(640, 360).with_error_band(
        ErrorBandSeries::new(
            vec![1.0, 2.0],
            vec![1.0, 2.0],
            vec![0.2, 0.2],
            [0, 200, 200, 255],
        )
        .unwrap(),
    );
    ok_log_band.base.y_scale = AxisScale::Log10;
    assert!(ok_log_band.render(&font, &style).is_ok());

    assert!(
        ContourSeries::new(
            vec![1.0, 2.0],
            vec![1.0, 2.0],
            vec![1.0; 4],
            vec![],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![1.0, 2.0],
            vec![1.0, 2.0],
            vec![1.0; 4],
            vec![f64::NAN],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![2.0, 1.0],
            vec![1.0, 2.0],
            vec![1.0; 4],
            vec![1.0],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![1.0, 1.0],
            vec![1.0, 2.0],
            vec![1.0; 4],
            vec![1.0],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![1.0, 2.0],
            vec![1.0, 2.0],
            vec![1.0; 3],
            vec![1.0],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![1.0, 2.0],
            vec![1.0, 2.0],
            vec![1.0, f64::NAN, 1.0, 1.0],
            vec![1.0],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    assert!(
        ContourSeries::new(
            vec![1.0],
            vec![1.0, 2.0],
            vec![1.0; 2],
            vec![1.0],
            [1, 2, 3, 255]
        )
        .is_err()
    );
    let zero_x_contour = ContourSeries::new(
        vec![0.0, 1.0, 2.0],
        vec![0.0, 1.0, 2.0],
        vec![0.0, 1.0, 2.0, 1.0, 2.0, 3.0, 2.0, 3.0, 4.0],
        vec![1.5],
        [1, 2, 3, 255],
    )
    .unwrap();
    let mut bad_log_contour = Chart::new(640, 360).with_contour(zero_x_contour);
    bad_log_contour.base.x_scale = AxisScale::Log10;
    assert!(bad_log_contour.render(&font, &style).is_err());
    assert!(bad_log_contour.to_svg(&font, &style).is_err());
    assert!(Chart::new(640, 360).render(&font, &style).is_err());
}
