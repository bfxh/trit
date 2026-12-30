use trit_viz::{
    ColorMap, CurveSeries, Figure, FigurePanel, Font, Heatmap, Image, Plot1D, TextStyle, parse_npy,
};

fn npy_with_shape(shape: &str, values: &[f64]) -> Vec<u8> {
    let mut header =
        format!("{{'descr': '<f8', 'fortran_order': False, 'shape': {shape}, }}").into_bytes();
    while (header.len() + 1) % 64 != 0 {
        header.push(b' ');
    }
    header.push(b'\n');
    let mut bytes = b"\x93NUMPY".to_vec();
    bytes.push(1);
    bytes.push(0);
    bytes.extend_from_slice(&(header.len() as u16).to_le_bytes());
    bytes.extend_from_slice(&header);
    for value in values {
        bytes.extend_from_slice(&value.to_le_bytes());
    }
    bytes
}

fn npy_2d(values: &[f64], rows: usize, cols: usize) -> Vec<u8> {
    npy_with_shape(&format!("({rows}, {cols})"), values)
}

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn fnv1a(image: &Image) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for byte in &image.rgba {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(0x0100_0000_01b3);
    }
    hash
}

fn color_centroid(image: &Image, color: [u8; 4]) -> (usize, f64, f64) {
    let width = usize::from(image.width);
    let mut count = 0_usize;
    let mut sum_x = 0_u64;
    let mut sum_y = 0_u64;
    for (y, row) in image.rgba.chunks_exact(4 * width).enumerate() {
        for (x, pixel) in row.as_chunks::<4>().0.iter().enumerate() {
            if *pixel == color {
                count += 1;
                sum_x += x as u64;
                sum_y += y as u64;
            }
        }
    }
    assert!(count > 0, "expected color {color:?} in image");
    (
        count,
        sum_x as f64 / count as f64,
        sum_y as f64 / count as f64,
    )
}

fn grayscale_map() -> ColorMap {
    ColorMap::new(vec![(0.0, [0, 0, 0, 255]), (1.0, [255, 255, 255, 255])])
        .expect("two-stop grayscale map must build")
}

fn sample_matrix() -> Heatmap {
    let rows = 6;
    let cols = 8;
    let data = (0..rows * cols)
        .map(|index| {
            let row = index / cols;
            let col = index % cols;
            ((row as f64) * 0.7 - (col as f64) * 0.4).sin() + 0.25 * (row * col) as f64 / 40.0
        })
        .collect();
    Heatmap::new(520, 360, rows, cols, data).expect("sample heatmap must construct")
}

#[test]
fn heatmap_constructors_validate_shapes_and_extent() {
    let font = fixture_font();
    let style = TextStyle::new(13, [230, 236, 245, 255]);
    assert!(Heatmap::new(300, 200, 0, 2, Vec::new()).is_err());
    assert!(Heatmap::new(300, 200, 2, 0, Vec::new()).is_err());
    assert!(Heatmap::new(300, 200, 2, 2, vec![1.0]).is_err());
    let heatmap = Heatmap::new(300, 200, 2, 2, vec![0.0, 1.0, 2.0, 3.0]).unwrap();
    assert_eq!((heatmap.rows, heatmap.cols), (2, 2));

    let matrix = parse_npy(&npy_2d(&[1.0, 2.0, 3.0, 4.0], 2, 2)).unwrap();
    assert!(Heatmap::from_npy(&matrix, 300, 200).is_ok());
    let one_dimensional = parse_npy(&npy_with_shape("(2,)", &[1.0, 2.0])).unwrap();
    assert!(Heatmap::from_npy(&one_dimensional, 300, 200).is_err());
    let scalar = parse_npy(&npy_with_shape("()", &[3.0])).unwrap();
    assert!(Heatmap::from_npy(&scalar, 300, 200).is_err());

    for (min, max) in [
        (f64::NAN, 1.0),
        (0.0, f64::INFINITY),
        (1.0, 1.0),
        (2.0, 1.0),
    ] {
        assert!(heatmap.clone().with_range(min, max).is_err());
    }
    assert!(heatmap.clone().with_range(0.0, 3.0).is_ok());
    for (x_min, x_max, bottom, top) in [
        (f64::NAN, 1.0, 0.0, 1.0),
        (0.0, f64::INFINITY, 0.0, 1.0),
        (1.0, 1.0, 0.0, 1.0),
        (0.0, 1.0, 1.0, 1.0),
        (0.0, 1.0, 0.0, f64::NEG_INFINITY),
    ] {
        assert!(
            heatmap
                .clone()
                .with_extent(x_min, x_max, bottom, top)
                .is_err()
        );
    }
    assert!(heatmap.clone().with_extent(0.0, 1.0, 1.0, 0.0).is_ok());

    let nan_data = Heatmap::new(300, 200, 2, 2, vec![f64::NAN; 4]).unwrap();
    assert!(nan_data.render(&font, &style).is_err());
    assert!(
        nan_data
            .with_range(0.0, 1.0)
            .unwrap()
            .render(&font, &style)
            .is_ok()
    );
    assert!(
        Heatmap::new(0, 200, 2, 2, vec![0.0; 4])
            .unwrap()
            .render(&font, &style)
            .is_err()
    );
    let tiny_style = TextStyle::new(0, [255, 255, 255, 255]);
    assert!(heatmap.render(&font, &tiny_style).is_err());
    let mut broken = heatmap.clone();
    broken.data.pop();
    assert!(broken.render(&font, &style).is_err());
}

#[test]
fn parses_two_dimensional_npy_into_heatmap() {
    let values = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0];
    let bytes = npy_2d(&values, 2, 3);
    let array = parse_npy(&bytes).expect("2D f8 npy must parse");
    assert_eq!(array.shape(), &[2, 3]);
    let heatmap = Heatmap::from_npy(&array, 420, 300).expect("2D npy must build heatmap");
    assert_eq!((heatmap.rows, heatmap.cols), (2, 3));
    assert_eq!(heatmap.data, values);
    let image = heatmap
        .render(&fixture_font(), &TextStyle::new(13, [230, 236, 245, 255]))
        .expect("npy heatmap must render");
    assert_eq!((image.width, image.height), (420, 300));
}

#[test]
fn preserves_matrix_orientation() {
    let font = fixture_font();
    let style = TextStyle::new(12, [255, 0, 255, 255]);
    let horizontal = Heatmap::new(320, 220, 1, 2, vec![0.0, 1.0])
        .unwrap()
        .with_color_map(grayscale_map())
        .with_background([255, 0, 255, 255])
        .with_range(0.0, 1.0)
        .unwrap()
        .with_colorbar(false)
        .render(&font, &style)
        .unwrap();
    let (black_count, black_x, _) = color_centroid(&horizontal, [0, 0, 0, 255]);
    let (white_count, white_x, _) = color_centroid(&horizontal, [255, 255, 255, 255]);
    assert!(black_count > 50 && white_count > 50);
    assert!(
        white_x > black_x + 10.0,
        "column 1 must render to the right of column 0"
    );

    let vertical = Heatmap::new(220, 320, 2, 1, vec![0.0, 1.0])
        .unwrap()
        .with_color_map(grayscale_map())
        .with_background([255, 0, 255, 255])
        .with_range(0.0, 1.0)
        .unwrap()
        .with_colorbar(false)
        .render(&font, &style)
        .unwrap();
    let (black_count, _, black_y) = color_centroid(&vertical, [0, 0, 0, 255]);
    let (white_count, _, white_y) = color_centroid(&vertical, [255, 255, 255, 255]);
    assert!(black_count > 50 && white_count > 50);
    assert!(white_y > black_y + 10.0, "row 1 must render below row 0");
}

#[test]
fn handles_non_finite_cells_and_colorbar() {
    let font = fixture_font();
    let style = TextStyle::new(12, [230, 236, 245, 255]);
    let base = Heatmap::new(480, 320, 2, 2, vec![f64::NAN, 2.0, 4.0, f64::INFINITY])
        .unwrap()
        .with_color_map(grayscale_map());
    let without_bar = base
        .clone()
        .with_colorbar(false)
        .render(&font, &style)
        .unwrap();
    let with_bar = base
        .clone()
        .with_colorbar(true)
        .render(&font, &style)
        .unwrap();
    assert_eq!((without_bar.width, without_bar.height), (480, 320));
    assert_eq!((with_bar.width, with_bar.height), (480, 320));
    assert_ne!(fnv1a(&without_bar), fnv1a(&with_bar));
    let (_, _, _) = color_centroid(&without_bar, [0, 0, 0, 255]);
    let (_, _, _) = color_centroid(&without_bar, [255, 255, 255, 255]);
    let explicit = base
        .with_range(-2.0, 2.0)
        .unwrap()
        .with_colorbar(true)
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&with_bar), fnv1a(&explicit));
}

#[test]
fn renders_title_labels_extent_and_light_background() {
    let font = fixture_font();
    let dark_style = TextStyle::new(13, [230, 236, 245, 255]);
    let light_style = TextStyle::new(13, [24, 28, 36, 255]);
    let base = sample_matrix()
        .with_title("HEATMAP")
        .with_labels("x", "y")
        .with_extent(-2.0, 2.0, -1.0, 1.0)
        .unwrap()
        .with_colorbar(true);
    let dark = base.render(&font, &dark_style).unwrap();
    let light = base
        .clone()
        .with_background([244, 246, 250, 255])
        .render(&font, &light_style)
        .unwrap();
    let different_extent = sample_matrix()
        .with_title("HEATMAP")
        .with_labels("x", "y")
        .with_extent(0.0, 8.0, 6.0, 0.0)
        .unwrap()
        .with_colorbar(true)
        .render(&font, &dark_style)
        .unwrap();
    assert_eq!((dark.width, dark.height), (520, 360));
    assert_ne!(fnv1a(&dark), fnv1a(&light));
    assert_ne!(fnv1a(&dark), fnv1a(&different_extent));
    assert_ne!(fnv1a(&base.render(&font, &dark_style).unwrap()), 0);
}

#[test]
fn heatmap_pixel_regression_checksum() {
    let font = fixture_font();
    let style = TextStyle::new(13, [232, 238, 248, 255]);
    let image = sample_matrix()
        .with_title("TRIT-VIZ 2D HEATMAP")
        .with_labels("column", "row")
        .with_extent(-3.0, 3.0, -1.0, 1.0)
        .unwrap()
        .with_colorbar(true)
        .render(&font, &style)
        .unwrap();
    assert_eq!(
        fnv1a(&image),
        0x966b_ad83_e70d_f121,
        "heatmap pixels changed; update only after verifying the layout diff"
    );
}

#[test]
fn figure_renders_mixed_subplots_and_validation() {
    let font = fixture_font();
    let style = TextStyle::new(12, [230, 236, 245, 255]);
    let x: Vec<f64> = (0..32).map(|index| index as f64 * 0.2).collect();
    let y: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let curve = Plot1D::new(320, 220)
        .with_title("CURVE")
        .with_series(CurveSeries::line(x, y, [86, 180, 255, 255]).unwrap());
    let heatmap = sample_matrix().with_title("HEATMAP").with_colorbar(false);
    let figure = Figure::new(760, 360, 1, 2)
        .unwrap()
        .with_title("MIXED SUBPLOTS")
        .with_gap(12)
        .with_panel(FigurePanel::curve(curve).with_label("(a)"))
        .with_panel(FigurePanel::heatmap(heatmap).with_label("(b)"));
    let image = figure.render(&font, &style).unwrap();
    assert_eq!((image.width, image.height), (760, 360));
    let mut unlabeled = figure.clone();
    unlabeled.panels[0].label.clear();
    unlabeled.panels[1].label.clear();
    assert_ne!(
        fnv1a(&image),
        fnv1a(&unlabeled.render(&font, &style).unwrap())
    );

    assert!(Figure::new(600, 400, 0, 1).is_err());
    assert!(Figure::new(600, 400, 1, 0).is_err());
    let empty = Figure::new(600, 400, 1, 1).unwrap();
    assert!(empty.render(&font, &style).is_err());
    let too_many = Figure::new(600, 400, 1, 1)
        .unwrap()
        .with_panel(FigurePanel::heatmap(sample_matrix()))
        .with_panel(FigurePanel::heatmap(sample_matrix()));
    assert!(too_many.render(&font, &style).is_err());
    let tiny = Figure::new(120, 90, 2, 2)
        .unwrap()
        .with_panel(FigurePanel::heatmap(sample_matrix()));
    assert!(tiny.render(&font, &style).is_err());

    let partial = Figure::new(640, 440, 2, 2)
        .unwrap()
        .with_title("PARTIAL GRID")
        .with_gap(8)
        .with_panel(
            FigurePanel::heatmap(sample_matrix().with_title("ONLY PANEL")).with_label("(a)"),
        );
    let partial_image = partial.render(&font, &style).unwrap();
    assert_eq!((partial_image.width, partial_image.height), (640, 440));
    assert_ne!(fnv1a(&partial_image), 0);
}
