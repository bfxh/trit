use trit_viz::{
    BoxSeries, Chart, ContourSeries, CurveSeries, DistributionOrientation, ErrorBandSeries, Figure,
    FigureCell, FigurePanel, Font, Heatmap, Plot1D, QuiverLayer, StepSeries, StepStyle,
    StreamlineLayer, TextStyle, ViolinSeries, encode_svg, write_png, write_svg,
};

pub fn run() -> Result<(), Box<dyn std::error::Error>> {
    let font_path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    let font = Font::load(font_path)?;
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let rows = 32;
    let cols = 32;
    let mut data = Vec::with_capacity(rows * cols);
    let mut u = Vec::with_capacity(rows * cols);
    let mut v = Vec::with_capacity(rows * cols);
    for row in 0..rows {
        let y = row as f64 / (rows - 1) as f64 * 2.0 - 1.0;
        for col in 0..cols {
            let x = col as f64 / (cols - 1) as f64 * 2.0 - 1.0;
            let radius = (x * x + y * y).sqrt();
            data.push((-radius * radius * 3.0).exp());
            u.push(-y);
            v.push(x);
        }
    }
    let heatmap = Heatmap::new(560, 460, rows, cols, data)
        .map_err(|error| format!("heatmap: {error}"))?
        .with_title("Vortex field with contour + quiver + streamlines")
        .with_labels("x", "y")
        .with_contour(
            trit_viz::ContourLayer::new(vec![0.15, 0.35, 0.6], [245, 248, 255, 190])
                .map_err(|error| format!("contour: {error}"))?,
        )
        .with_quiver(
            QuiverLayer::new(u.clone(), v.clone())
                .map_err(|error| format!("quiver: {error}"))?
                .with_stride(3)
                .map_err(|error| format!("quiver: {error}"))?
                .with_scale(0.45)
                .map_err(|error| format!("quiver: {error}"))?
                .with_color([255, 196, 84, 220]),
        )
        .with_streamlines(
            StreamlineLayer::new(
                u,
                v,
                vec![[0.35, 1.0], [1.0, 1.65], [1.65, 2.0], [0.5, 0.5]],
            )
            .map_err(|error| format!("streamline: {error}"))?
            .with_color([120, 235, 255, 255])
            .with_line_width(2),
        );
    write_png("plot_pack_heatmap.png", &heatmap.render(&font, &style)?)?;
    write_svg("plot_pack_heatmap.svg", &heatmap.to_svg(&font, &style)?)?;

    let groups = vec![
        vec![4.1, 4.4, 4.8, 5.2, 5.6, 6.1, 6.4, 6.8, 9.5],
        vec![5.5, 5.8, 6.0, 6.2, 6.5, 6.9, 7.3, 7.8],
        vec![3.2, 3.8, 4.2, 4.6, 5.0, 5.5, 6.0, 6.5, 7.0, 7.5],
        vec![6.0, 6.4, 6.7, 7.0, 7.2, 7.5, 7.9, 8.2, 8.5],
    ];
    let positions: Vec<f64> = (0..groups.len()).map(|index| index as f64).collect();
    let boxes = BoxSeries::new(positions.clone(), groups.clone(), 0.48, [255, 150, 90, 150])
        .map_err(|error| format!("box: {error}"))?
        .with_points(2)
        .with_label("box");
    let violins = ViolinSeries::new(
        positions.clone(),
        groups.clone(),
        0.62,
        [110, 190, 255, 120],
    )
    .map_err(|error| format!("violin: {error}"))?
    .with_label("violin")
    .with_density_points(72)
    .map_err(|error| format!("violin: {error}"))?;
    let mut chart = Chart::new(720, 440)
        .with_box(boxes)
        .with_violin(violins)
        .with_series(
            CurveSeries::line(vec![0.0, 3.0], vec![6.2, 7.2], [250, 225, 120, 255])
                .map_err(|error| format!("curve: {error}"))?
                .with_markers(3)
                .with_label("trend"),
        );
    chart.base.title = "Distribution: box plot + violin plot".into();
    chart.base.x_label = "group".into();
    chart.base.y_label = "measurement".into();
    write_png("plot_pack_distribution.png", &chart.render(&font, &style)?)?;
    write_svg("plot_pack_chart.svg", &chart.to_svg(&font, &style)?)?;

    let mut horizontal = Chart::new(720, 440)
        .with_box(
            BoxSeries::new(positions.clone(), groups.clone(), 0.48, [255, 150, 90, 170])
                .map_err(|error| format!("box: {error}"))?
                .with_orientation(DistributionOrientation::Horizontal)
                .with_points(2)
                .with_label("box"),
        )
        .with_violin(
            ViolinSeries::new(positions, groups, 0.62, [110, 190, 255, 130])
                .map_err(|error| format!("violin: {error}"))?
                .with_orientation(DistributionOrientation::Horizontal)
                .with_label("violin")
                .with_density_points(72)
                .map_err(|error| format!("violin: {error}"))?,
        );
    horizontal.base.title = "Distribution: horizontal box + violin with points".into();
    horizontal.base.x_label = "measurement".into();
    horizontal.base.y_label = "group".into();
    write_png(
        "plot_pack_distribution_horizontal.png",
        &horizontal.render(&font, &style)?,
    )?;
    write_svg(
        "plot_pack_distribution_horizontal.svg",
        &horizontal.to_svg(&font, &style)?,
    )?;

    let samples = 40;
    let curve_x: Vec<f64> = (0..samples).map(|index| index as f64 * 0.25).collect();
    let curve_y: Vec<f64> = curve_x
        .iter()
        .map(|value| (value * 1.4).sin() * (-value * 0.08).exp())
        .collect();
    let plot = Plot1D::new(640, 400)
        .with_title("Plot1D SVG export with error bars")
        .with_labels("x", "y")
        .with_series(
            CurveSeries::line(curve_x, curve_y, [120, 200, 255, 255])
                .map_err(|error| format!("curve: {error}"))?
                .with_label("damped sin")
                .with_markers(2)
                .with_error_y(vec![0.15; samples])
                .map_err(|error| format!("curve errors: {error}"))?,
        );
    write_png("plot_pack_plot1d.png", &plot.render(&font, &style)?)?;
    write_svg("plot_pack_plot1d.svg", &plot.to_svg(&font, &style)?)?;

    let grid_x: Vec<f64> = (0..6).map(|index| index as f64).collect();
    let grid_y: Vec<f64> = (0..6).map(|index| index as f64).collect();
    let mut values = Vec::with_capacity(36);
    for &row in &grid_y {
        for &col in &grid_x {
            let dx = col - 2.5;
            let dy = row - 2.5;
            values.push((dx * dx + dy * dy).sqrt());
        }
    }
    let contour = ContourSeries::new(
        grid_x,
        grid_y,
        values,
        vec![0.8, 1.6, 2.4],
        [255, 110, 220, 230],
    )
    .map_err(|error| format!("contour series: {error}"))?
    .with_label("radius");
    let band = ErrorBandSeries::new(
        vec![0.2, 1.2, 2.2, 3.2, 4.2, 5.2],
        vec![3.2, 3.0, 2.6, 2.7, 3.1, 3.3],
        vec![0.35, 0.3, 0.25, 0.3, 0.35, 0.3],
        [70, 200, 160, 120],
    )
    .map_err(|error| format!("error band: {error}"))?
    .with_label("confidence");
    let steps = StepSeries::new(
        vec![0.2, 1.4, 2.4, 3.4, 4.4, 5.2],
        vec![1.0, 1.4, 1.2, 1.9, 1.6, 2.0],
        [255, 180, 80, 255],
    )
    .map_err(|error| format!("steps: {error}"))?
    .with_style(StepStyle::Post)
    .with_markers(3)
    .with_label("schedule");
    let mut overlays = Chart::new(720, 440)
        .with_contour(contour)
        .with_error_band(band)
        .with_step(steps);
    overlays.base.title = "Overlays: contour + error band + step".into();
    overlays.base.x_label = "x".into();
    overlays.base.y_label = "y".into();
    write_png("plot_pack_overlays.png", &overlays.render(&font, &style)?)?;
    write_svg("plot_pack_overlays.svg", &overlays.to_svg(&font, &style)?)?;

    let figure = Figure::new(900, 600, 2, 2)
        .map_err(|error| format!("figure: {error}"))?
        .with_title("Figure SVG: curve and heatmap panels")
        .with_cell(FigureCell::new(
            FigurePanel::curve(plot.clone()).with_label("(a)"),
            0,
            0,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::curve(plot).with_label("(b)"),
            0,
            1,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(heatmap.clone()).with_label("(c)"),
            1,
            0,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(heatmap).with_label("(d)"),
            1,
            1,
        ));
    write_png("plot_pack_figure.png", &figure.render(&font, &style)?)?;
    write_svg("plot_pack_figure.svg", &figure.to_svg(&font, &style)?)?;
    println!("{}", encode_svg(&overlays.to_svg(&font, &style)?)?.len());
    Ok(())
}
