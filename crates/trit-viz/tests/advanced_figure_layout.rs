use trit_viz::{Color, ColorMap, Figure, FigureCell, FigurePanel, Font, Heatmap, Image, TextStyle};

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn style() -> TextStyle {
    TextStyle::new(12, [0, 255, 0, 255])
}

fn solid_heatmap(color: Color) -> Heatmap {
    let map = ColorMap::new(vec![(0.0, color), (1.0, color)]).unwrap();
    Heatmap::new(120, 90, 1, 1, vec![0.0])
        .unwrap()
        .with_color_map(map)
        .with_background([255, 0, 255, 255])
        .with_colorbar(false)
}

fn bbox(image: &Image, color: Color) -> Option<(usize, usize, usize, usize, usize)> {
    let width = usize::from(image.width);
    let mut min_x = usize::MAX;
    let mut max_x = 0;
    let mut min_y = usize::MAX;
    let mut max_y = 0;
    let mut count = 0;
    for (y, row) in image.rgba.chunks_exact(4 * width).enumerate() {
        for (x, pixel) in row.as_chunks::<4>().0.iter().enumerate() {
            if *pixel == color {
                min_x = min_x.min(x);
                max_x = max_x.max(x);
                min_y = min_y.min(y);
                max_y = max_y.max(y);
                count += 1;
            }
        }
    }
    (count > 0).then_some((min_x, max_x, min_y, max_y, count))
}

#[test]
fn figure_cell_spans_columns_and_rows() {
    let font = fixture_font();
    let style = style();
    let top = [10, 20, 30, 255];
    let left = [200, 40, 40, 255];
    let right = [240, 240, 240, 255];
    let figure = Figure::new(760, 520, 2, 2)
        .unwrap()
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(solid_heatmap(top)), 0, 0)
                .with_span(1, 2)
                .unwrap(),
        )
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(solid_heatmap(left)),
            1,
            0,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(solid_heatmap(right)),
            1,
            1,
        ));
    let image = figure.render(&font, &style).unwrap();
    let top_box = bbox(&image, top).expect("top panel must be drawn");
    let left_box = bbox(&image, left).expect("bottom-left panel must be drawn");
    let right_box = bbox(&image, right).expect("bottom-right panel must be drawn");
    let top_width = top_box.1 - top_box.0 + 1;
    let left_width = left_box.1 - left_box.0 + 1;
    let right_width = right_box.1 - right_box.0 + 1;
    assert!(top_width > left_width * 3 / 2);
    assert!(top_width > right_width * 3 / 2);
    assert!((left_width as isize - right_width as isize).abs() <= 2);
    assert!(top_box.3 < left_box.2);
    assert!(top_box.3 < right_box.2);
    assert!(left_box.1 < right_box.0);
    assert!((left_box.2 as isize - right_box.2 as isize).abs() <= 2);
    assert!((left_box.3 as isize - right_box.3 as isize).abs() <= 2);

    let tall_figure = Figure::new(560, 620, 2, 2)
        .unwrap()
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(solid_heatmap(top)), 0, 0)
                .with_span(2, 1)
                .unwrap(),
        )
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(solid_heatmap(left)),
            0,
            1,
        ))
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(solid_heatmap(right)),
            1,
            1,
        ));
    let tall = tall_figure.render(&font, &style).unwrap();
    let tall_box = bbox(&tall, top).expect("left tall panel must be drawn");
    let upper_box = bbox(&tall, left).expect("upper-right panel must be drawn");
    let lower_box = bbox(&tall, right).expect("lower-right panel must be drawn");
    let tall_height = tall_box.3 - tall_box.2 + 1;
    let upper_height = upper_box.3 - upper_box.2 + 1;
    assert!(tall_height > upper_height * 3 / 2);
    assert!(tall_box.1 < upper_box.0);
    assert!(upper_box.3 < lower_box.2);
    assert!((upper_box.0 as isize - lower_box.0 as isize).abs() <= 2);
}

#[test]
fn figure_weights_control_unequal_tracks() {
    let font = fixture_font();
    let style = style();
    let black = [0, 0, 0, 255];
    let white = [255, 255, 255, 255];
    let wide = Figure::new(760, 360, 1, 2)
        .unwrap()
        .with_col_weights([3.0, 1.0])
        .unwrap()
        .with_panel(FigurePanel::heatmap(solid_heatmap(black)))
        .with_panel(FigurePanel::heatmap(solid_heatmap(white)));
    let image = wide.render(&font, &style).unwrap();
    let black_box = bbox(&image, black).unwrap();
    let white_box = bbox(&image, white).unwrap();
    let black_width = black_box.1 - black_box.0 + 1;
    let white_width = white_box.1 - white_box.0 + 1;
    assert!(black_width > white_width * 3 / 2);
    assert!(black_width < white_width * 4);
    assert!((black_box.2 as isize - white_box.2 as isize).abs() <= 2);
    assert!(black_box.1 < white_box.0);

    let tall = Figure::new(360, 640, 2, 1)
        .unwrap()
        .with_row_weights([1.0, 3.0])
        .unwrap()
        .with_panel(FigurePanel::heatmap(solid_heatmap(black)))
        .with_panel(FigurePanel::heatmap(solid_heatmap(white)));
    let image = tall.render(&font, &style).unwrap();
    let top_box = bbox(&image, black).unwrap();
    let bottom_box = bbox(&image, white).unwrap();
    let top_height = top_box.3 - top_box.2 + 1;
    let bottom_height = bottom_box.3 - bottom_box.2 + 1;
    assert!(bottom_height > top_height * 3 / 2);
    assert!(top_box.3 < bottom_box.2);
}

#[test]
fn figure_auto_panels_skip_explicit_cells_and_respect_public_panels() {
    let font = fixture_font();
    let style = style();
    let black = [0, 0, 0, 255];
    let white = [255, 255, 255, 255];
    let figure = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(FigureCell::new(
            FigurePanel::heatmap(solid_heatmap(black)),
            0,
            0,
        ))
        .with_panel(FigurePanel::heatmap(solid_heatmap(white)));
    let image = figure.render(&font, &style).unwrap();
    let black_box = bbox(&image, black).unwrap();
    let white_box = bbox(&image, white).unwrap();
    assert!(white_box.0 > black_box.1);

    let mut direct = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_title("DIRECT PANELS");
    direct
        .panels
        .push(FigurePanel::heatmap(solid_heatmap(black)));
    direct
        .panels
        .push(FigurePanel::heatmap(solid_heatmap(white)));
    let direct_image = direct.render(&font, &style).unwrap();
    let black_box = bbox(&direct_image, black).unwrap();
    let white_box = bbox(&direct_image, white).unwrap();
    assert!(white_box.0 > black_box.1);

    let full = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(
            FigureCell::new(FigurePanel::heatmap(solid_heatmap(black)), 0, 0)
                .with_span(2, 2)
                .unwrap(),
        )
        .with_panel(FigurePanel::heatmap(solid_heatmap(white)));
    assert!(full.render(&font, &style).is_err());
}

#[test]
fn figure_layout_validation_is_explicit() {
    let font = fixture_font();
    let style = style();
    let cell = FigureCell::new(FigurePanel::heatmap(solid_heatmap([1, 2, 3, 255])), 1, 2);
    assert_eq!(
        (cell.row, cell.col, cell.row_span, cell.col_span),
        (1, 2, 1, 1)
    );
    assert!(cell.clone().with_span(0, 1).is_err());
    assert!(cell.clone().with_span(1, 0).is_err());
    let spanned = cell.with_span(2, 3).unwrap();
    assert_eq!((spanned.row_span, spanned.col_span), (2, 3));

    let base = Figure::new(640, 420, 2, 2).unwrap();
    assert!(base.clone().with_col_weights([1.0]).is_err());
    assert!(base.clone().with_col_weights([1.0, 0.0]).is_err());
    assert!(base.clone().with_col_weights([1.0, -1.0]).is_err());
    assert!(base.clone().with_col_weights([1.0, f64::NAN]).is_err());
    assert!(base.clone().with_row_weights([1.0, f64::INFINITY]).is_err());
    assert!(
        base.clone()
            .with_col_weights([2.0, 1.0])
            .unwrap()
            .with_row_weights([1.0, 2.0])
            .is_ok()
    );

    let panel = || FigurePanel::heatmap(solid_heatmap([1, 2, 3, 255]));
    let out_of_bounds = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(FigureCell::new(panel(), 2, 0));
    assert!(out_of_bounds.render(&font, &style).is_err());
    let span_overflow = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(FigureCell::new(panel(), 1, 1).with_span(2, 1).unwrap());
    assert!(span_overflow.render(&font, &style).is_err());
    let overlap = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(FigureCell::new(panel(), 0, 0).with_span(1, 2).unwrap())
        .with_cell(FigureCell::new(panel(), 0, 1));
    assert!(overlap.render(&font, &style).is_err());
    let zero_span = Figure::new(640, 420, 2, 2).unwrap().with_cell(FigureCell {
        panel: panel(),
        row: 0,
        col: 0,
        row_span: 0,
        col_span: 1,
    });
    assert!(zero_span.render(&font, &style).is_err());
    let mut stale_weights = Figure::new(640, 420, 1, 2)
        .unwrap()
        .with_col_weights([2.0, 1.0])
        .unwrap()
        .with_panel(panel());
    stale_weights.cols = 1;
    assert!(stale_weights.render(&font, &style).is_err());
    let mut fewer_panels = Figure::new(640, 420, 2, 2)
        .unwrap()
        .with_cell(FigureCell::new(panel(), 0, 0))
        .with_cell(FigureCell::new(panel(), 1, 1));
    fewer_panels.panels.pop();
    assert!(fewer_panels.render(&font, &style).is_err());
}
