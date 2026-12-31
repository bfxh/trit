use trit_viz::{
    BoxSeries, Chart, CurveSeries, Font, Heatmap, QuiverLayer, StreamlineLayer, TextStyle,
    ViolinSeries, encode_svg, write_png, write_svg,
};

fn main() -> Result<(), Box<dyn std::error::Error>> {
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
        .with_title("Vortex field with quiver + streamlines")
        .with_labels("x", "y")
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

    let groups = vec![
        vec![4.1, 4.4, 4.8, 5.2, 5.6, 6.1, 6.4, 6.8, 9.5],
        vec![5.5, 5.8, 6.0, 6.2, 6.5, 6.9, 7.3, 7.8],
        vec![3.2, 3.8, 4.2, 4.6, 5.0, 5.5, 6.0, 6.5, 7.0, 7.5],
        vec![6.0, 6.4, 6.7, 7.0, 7.2, 7.5, 7.9, 8.2, 8.5],
    ];
    let positions: Vec<f64> = (0..groups.len()).map(|index| index as f64).collect();
    let boxes = BoxSeries::new(positions.clone(), groups.clone(), 0.48, [255, 150, 90, 150])
        .map_err(|error| format!("box: {error}"))?
        .with_label("box");
    let violins = ViolinSeries::new(positions, groups, 0.62, [110, 190, 255, 120])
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
    println!("{}", encode_svg(&chart.to_svg(&font, &style)?)?.len());
    Ok(())
}
