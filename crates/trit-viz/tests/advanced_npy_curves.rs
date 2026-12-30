use trit_viz::{
    AxisScale, CurveSeries, Font, Image, NpyArray, Plot1D, TextStyle, parse_npy, read_npy,
};

fn header_dict(descr: &str, fortran: bool, shape: &[usize]) -> String {
    let shape_text = if shape.is_empty() {
        "()".to_owned()
    } else if shape.len() == 1 {
        format!("({},)", shape[0])
    } else {
        format!(
            "({})",
            shape
                .iter()
                .map(usize::to_string)
                .collect::<Vec<_>>()
                .join(", ")
        )
    };
    format!(
        "{{'descr': '{}', 'fortran_order': {}, 'shape': {}, }}",
        descr,
        if fortran { "True" } else { "False" },
        shape_text
    )
}

fn npy_bytes(version: u8, descr: &str, fortran: bool, shape: &[usize], payload: &[u8]) -> Vec<u8> {
    let mut header = header_dict(descr, fortran, shape).into_bytes();
    while (header.len() + 1) % 64 != 0 {
        header.push(b' ');
    }
    header.push(b'\n');
    let mut bytes = b"\x93NUMPY".to_vec();
    bytes.push(version);
    bytes.push(0);
    match version {
        1 => bytes.extend_from_slice(&(header.len() as u16).to_le_bytes()),
        2 | 3 => bytes.extend_from_slice(&(header.len() as u32).to_le_bytes()),
        _ => unreachable!(),
    }
    bytes.extend_from_slice(&header);
    bytes.extend_from_slice(payload);
    bytes
}

fn npy_v1(descr: &str, shape: &[usize], payload: &[u8]) -> Vec<u8> {
    npy_bytes(1, descr, false, shape, payload)
}

fn f64_payload(values: &[f64]) -> Vec<u8> {
    values
        .iter()
        .flat_map(|value| value.to_le_bytes())
        .collect()
}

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

fn red_pixels(image: &Image) -> usize {
    image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| **pixel == [255, 0, 0, 255])
        .count()
}

#[test]
fn parses_versions_and_little_endian_dtypes() {
    let payload = f64_payload(&[1.5, -2.25, 3.0]);
    for version in [1, 2, 3] {
        let bytes = npy_bytes(version, "<f8", false, &[3], &payload);
        let array = parse_npy(&bytes).expect("f8 array must parse");
        assert_eq!(array.shape(), &[3]);
        assert_eq!(array.as_1d().unwrap(), &[1.5, -2.25, 3.0]);
        assert_eq!(array.len(), 3);
        assert!(!array.is_empty());
        assert_eq!(array.get(&[1]), Some(-2.25));
        assert_eq!(array.get(&[3]), None);
        assert_eq!(array.get(&[0, 0]), None);
        assert_eq!(array.clone().into_data(), vec![1.5, -2.25, 3.0]);
    }

    let f32_payload: Vec<u8> = [1.25_f32, -0.5]
        .iter()
        .flat_map(|value| value.to_le_bytes())
        .collect();
    let array = parse_npy(&npy_v1("<f4", &[2], &f32_payload)).unwrap();
    assert_eq!(array.data(), &[1.25, -0.5]);

    let array = parse_npy(&npy_v1("|i1", &[3], &[0xff, 0x01, 0x80])).unwrap();
    assert_eq!(array.data(), &[-1.0, 1.0, -128.0]);
    let array = parse_npy(&npy_v1("<i2", &[2], &[0x00, 0x80, 0xff, 0x7f])).unwrap();
    assert_eq!(array.data(), &[-32768.0, 32767.0]);
    let mut i32_payload = Vec::new();
    i32_payload.extend_from_slice(&i32::MIN.to_le_bytes());
    i32_payload.extend_from_slice(&i32::MAX.to_le_bytes());
    let array = parse_npy(&npy_v1("<i4", &[2], &i32_payload)).unwrap();
    assert_eq!(array.data(), &[f64::from(i32::MIN), f64::from(i32::MAX)]);
    let mut i64_payload = Vec::new();
    i64_payload.extend_from_slice(&(-5_i64).to_le_bytes());
    i64_payload.extend_from_slice(&9_i64.to_le_bytes());
    let array = parse_npy(&npy_v1("<i8", &[2], &i64_payload)).unwrap();
    assert_eq!(array.data(), &[-5.0, 9.0]);

    let array = parse_npy(&npy_v1("|u1", &[2], &[0, 255])).unwrap();
    assert_eq!(array.data(), &[0.0, 255.0]);
    let array = parse_npy(&npy_v1("<u2", &[1], &[0x34, 0x12])).unwrap();
    assert_eq!(array.data(), &[0x1234_u16 as f64]);
    let array = parse_npy(&npy_v1("<u4", &[1], &[1, 0, 0, 0])).unwrap();
    assert_eq!(array.data(), &[1.0]);
    let array = parse_npy(&npy_v1("<u8", &[1], &1_u64.to_le_bytes())).unwrap();
    assert_eq!(array.data(), &[1.0]);
    let array = parse_npy(&npy_v1("|b1", &[2], &[0, 7])).unwrap();
    assert_eq!(array.data(), &[0.0, 1.0]);
}

#[test]
fn parses_big_endian_and_scalar_and_empty_shapes() {
    let payload: Vec<u8> = [1.5_f64, -2.0]
        .iter()
        .flat_map(|value| value.to_be_bytes())
        .collect();
    let array = parse_npy(&npy_v1(">f8", &[2], &payload)).unwrap();
    assert_eq!(array.data(), &[1.5, -2.0]);
    let array = parse_npy(&npy_v1(">i2", &[1], &(-2_i16).to_be_bytes())).unwrap();
    assert_eq!(array.data(), &[-2.0]);
    let array = parse_npy(&npy_v1(">u4", &[1], &7_u32.to_be_bytes())).unwrap();
    assert_eq!(array.data(), &[7.0]);

    let scalar = parse_npy(&npy_v1("<f8", &[], &42.0_f64.to_le_bytes())).unwrap();
    assert!(scalar.shape().is_empty());
    assert_eq!(scalar.data(), &[42.0]);
    assert!(scalar.get(&[]).is_some());
    assert!(scalar.as_1d().is_err());

    let empty = parse_npy(&npy_v1("<f8", &[0], &[])).unwrap();
    assert!(empty.is_empty());
    assert_eq!(empty.as_1d().unwrap(), &[] as &[f64]);
    let empty_matrix = parse_npy(&npy_v1("<f4", &[2, 0], &[])).unwrap();
    assert_eq!(empty_matrix.shape(), &[2, 0]);
    assert!(empty_matrix.is_empty());
}

#[test]
fn parses_fortran_order_into_c_order() {
    let values = [1.0_f64, 2.0, 3.0, 4.0, 5.0, 6.0];
    let bytes = npy_bytes(1, "<f8", true, &[2, 3], &f64_payload(&values));
    let array = parse_npy(&bytes).unwrap();
    assert_eq!(array.data(), &[1.0, 3.0, 5.0, 2.0, 4.0, 6.0]);
    assert_eq!(array.get(&[0, 2]), Some(5.0));
    assert_eq!(array.get(&[1, 2]), Some(6.0));

    let shaped = parse_npy(&npy_bytes(
        2,
        "<f8",
        true,
        &[2, 2, 2],
        &f64_payload(&[1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]),
    ))
    .unwrap();
    assert_eq!(shaped.data(), &[1.0, 5.0, 3.0, 7.0, 2.0, 6.0, 4.0, 8.0]);
    assert_eq!(shaped.get(&[1, 0, 1]), Some(6.0));
}

#[test]
fn read_npy_reports_io_and_parse_errors() {
    let dir = std::env::temp_dir().join(format!("trit-viz-npy-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("sample.npy");
    std::fs::write(&path, npy_v1("<f8", &[2], &f64_payload(&[1.25, 3.5]))).unwrap();
    let array = read_npy(&path).unwrap();
    assert_eq!(array.data(), &[1.25, 3.5]);
    assert!(read_npy(dir.join("missing.npy")).is_err());
    let _ = std::fs::remove_file(&path);
    let _ = std::fs::remove_dir(&dir);

    let valid = npy_v1("<f8", &[2], &f64_payload(&[1.0, 2.0]));
    assert!(parse_npy(b"not npy").is_err());
    assert!(parse_npy(&valid[..9]).is_err());
    assert!(parse_npy(&valid[..valid.len() - 1]).is_err());
    let mut extra = valid.clone();
    extra.push(0);
    assert!(parse_npy(&extra).is_err());

    let bad_versions = [(1, 1), (2, 3), (3, 1), (4, 0)];
    for (major, minor) in bad_versions {
        let mut bytes = valid.clone();
        bytes[6] = major;
        bytes[7] = minor;
        assert!(parse_npy(&bytes).is_err());
    }
    assert!(parse_npy(&npy_v1("<f2", &[1], &[0, 0])).is_err());
    assert!(parse_npy(&npy_v1("<c8", &[1], &[0; 8])).is_err());
    assert!(parse_npy(&npy_v1("<i2", &[1], &[0])).is_err());
    assert!(parse_npy(&npy_v1("<f8", &[1], &[])).is_err());
    assert!(parse_npy(&npy_v1("<f8", &[999, 999], &[])).is_err());
}

#[test]
fn npy_parser_survives_corrupted_and_random_inputs() {
    let mut state = 0x1234_5678_9abc_def0_u64;
    let mut next = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        state
    };
    for _ in 0..300 {
        let len = (next() % 180) as usize;
        let mut bytes = vec![0_u8; len];
        for byte in &mut bytes {
            *byte = next() as u8;
        }
        if len >= 6 && next() & 1 == 0 {
            bytes[..6].copy_from_slice(b"\x93NUMPY");
        }
        assert!(parse_npy(&bytes).is_ok() || parse_npy(&bytes).is_err());
    }
    let valid = npy_v1("<f8", &[3], &f64_payload(&[1.0, 2.0, 3.0]));
    for index in 0..valid.len() {
        for replacement in [0_u8, 0x7f, 0xff] {
            let mut mutated = valid.clone();
            mutated[index] = replacement;
            let _ = parse_npy(&mutated);
        }
        let mut truncated = valid.clone();
        truncated.truncate(index);
        let _ = parse_npy(&truncated);
    }
}

#[test]
fn curve_constructors_validate_inputs() {
    assert!(CurveSeries::line(vec![], vec![], [255, 0, 0, 255]).is_err());
    assert!(CurveSeries::line(vec![1.0], vec![1.0, 2.0], [255, 0, 0, 255]).is_err());
    assert!(CurveSeries::scatter(vec![f64::NAN], vec![2.0], [255, 0, 0, 255], 3).is_ok());
    let series = CurveSeries::line(vec![1.0, 2.0], vec![3.0, 4.0], [255, 0, 0, 255]).unwrap();
    assert!(series.clone().with_error_x(vec![0.1]).is_err());
    assert!(series.clone().with_error_y(vec![0.1, f64::NAN]).is_err());
    assert!(series.clone().with_error_y(vec![0.1, -0.1]).is_err());
    assert!(series.clone().with_error_y(vec![0.1, 0.2]).is_ok());
    let plot = Plot1D::new(100, 80);
    assert!(plot.clone().with_x_range(1.0, 1.0).is_err());
    assert!(plot.clone().with_y_range(f64::NAN, 2.0).is_err());
    assert!(plot.with_x_range(-1.0, 1.0).is_ok());
}

#[test]
fn renders_curves_markers_errors_and_legend() {
    let font = fixture_font();
    let style = TextStyle::new(12, [235, 240, 248, 255]);
    let base = Plot1D::new(360, 240)
        .with_title("1D TEST")
        .with_labels("time", "value")
        .with_x_range(-1.0, 1.0)
        .unwrap()
        .with_y_range(-1.5, 1.5)
        .unwrap();
    let line = CurveSeries::line(vec![-1.0, 0.0, 1.0], vec![0.0, 0.0, 0.0], [255, 0, 0, 255])
        .unwrap()
        .with_label("flat");
    let scatter = CurveSeries::scatter(
        vec![-0.6, 0.0, 0.6],
        vec![0.7, -0.7, 0.7],
        [0, 180, 255, 255],
        3,
    )
    .unwrap()
    .with_label("points")
    .with_error_y(vec![0.1, 0.1, 0.1])
    .unwrap();
    let image = base
        .clone()
        .with_series(line.clone())
        .with_series(scatter.clone())
        .render(&font, &style)
        .unwrap();
    assert_eq!((image.width, image.height), (360, 240));
    let red = red_pixels(&image);
    assert!(
        red > 40,
        "horizontal line should have many red pixels, got {red}"
    );

    let no_legend = base
        .clone()
        .with_legend(false)
        .with_series(line.clone())
        .with_series(scatter.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&no_legend));
    assert!(red_pixels(&no_legend) > 40);

    let no_error = base
        .clone()
        .with_series(line.clone())
        .with_series(
            CurveSeries::scatter(
                vec![-0.6, 0.0, 0.6],
                vec![0.7, -0.7, 0.7],
                [0, 180, 255, 255],
                3,
            )
            .unwrap()
            .with_label("points"),
        )
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&no_error));

    let hidden_markers = base
        .with_series(line.with_markers(3))
        .with_series(scatter.clone())
        .render(&font, &style)
        .unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&hidden_markers));

    let light = Plot1D::new(240, 160)
        .with_background([250, 250, 248, 255])
        .with_series(scatter)
        .render(&font, &style)
        .unwrap();
    assert_eq!(light.rgba[..3], [250, 250, 248]);
}

#[test]
fn handles_log_scale_gaps_and_fixed_checksum() {
    let font = fixture_font();
    let style = TextStyle::new(12, [235, 240, 248, 255]);
    let x = vec![0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0];
    let y = vec![1.0, 10.0, f64::NAN, 1000.0, 0.0, 100.0, 10.0];
    let series = CurveSeries::line(x, y, [86, 180, 255, 255])
        .unwrap()
        .with_label("log")
        .with_markers(2);
    let plot = Plot1D::new(400, 260)
        .with_title("LOG CURVE")
        .with_x_scale(AxisScale::Linear)
        .with_y_scale(AxisScale::Log10)
        .with_series(series);
    let image = plot.render(&font, &style).unwrap();
    assert!(red_pixels(&image) == 0);
    assert_eq!(fnv1a(&image), 0xb185_d304_f563_4232);
    let with_legend = plot.with_legend(false).render(&font, &style).unwrap();
    assert_ne!(fnv1a(&image), fnv1a(&with_legend));
}

#[test]
fn curve_render_errors_are_explicit() {
    let font = fixture_font();
    let style = TextStyle::new(12, [235, 240, 248, 255]);
    let series =
        || CurveSeries::line(vec![1.0, 2.0], vec![1.0, 2.0], [255, 255, 255, 255]).unwrap();
    assert!(Plot1D::new(320, 200).render(&font, &style).is_err());

    let nan_series = CurveSeries::line(
        vec![f64::NAN, f64::INFINITY],
        vec![1.0, 2.0],
        [255, 255, 255, 255],
    )
    .unwrap();
    assert!(
        Plot1D::new(320, 200)
            .with_series(nan_series)
            .render(&font, &style)
            .is_err()
    );
    assert!(
        Plot1D::new(320, 200)
            .with_y_scale(AxisScale::Log10)
            .with_series(
                CurveSeries::line(vec![0.0, 1.0], vec![-1.0, 0.0], [255, 255, 255, 255]).unwrap()
            )
            .render(&font, &style)
            .is_err()
    );
    assert!(
        Plot1D::new(320, 200)
            .with_y_scale(AxisScale::Log10)
            .with_y_range(0.0, 10.0)
            .unwrap()
            .with_series(series())
            .render(&font, &style)
            .is_err()
    );
    assert!(
        CurveSeries::line(vec![1.0], vec![2.0], [255, 255, 255, 255])
            .unwrap()
            .with_error_y(vec![-1.0])
            .is_err()
    );
    assert!(
        Plot1D::new(60, 40)
            .with_title("too small")
            .with_labels("x", "y")
            .with_series(series())
            .render(&font, &style)
            .is_err()
    );
    assert!(
        Plot1D::new(320, 200)
            .with_series(series())
            .render(&font, &TextStyle::new(0, [255, 255, 255, 255]))
            .is_err()
    );
}

#[test]
fn npy_array_drives_curve_plot() {
    let font = fixture_font();
    let style = TextStyle::new(11, [235, 240, 248, 255]);
    let x_bytes = npy_v1("<f8", &[4], &f64_payload(&[0.0, 1.0, 2.0, 3.0]));
    let y_bytes = npy_v1("<f8", &[4], &f64_payload(&[0.0, 0.5, 2.0, 4.5]));
    let x: NpyArray = parse_npy(&x_bytes).unwrap();
    let y = parse_npy(&y_bytes).unwrap();
    let series = CurveSeries::line(
        x.as_1d().unwrap().to_vec(),
        y.as_1d().unwrap().to_vec(),
        [122, 226, 148, 255],
    )
    .unwrap()
    .with_label("y = x^2 / 2");
    let plot = Plot1D::new(360, 240)
        .with_title("NPY CURVE")
        .with_series(series)
        .with_series(
            CurveSeries::scatter(
                vec![0.0, 1.0, 2.0, 3.0],
                vec![0.0, 0.5, 2.0, 4.5],
                [255, 154, 72, 255],
                2,
            )
            .unwrap(),
        );
    let image = plot.render(&font, &style).unwrap();
    assert!(image.rgba.as_chunks::<4>().0.iter().any(|p| p[1] > 200));
    assert_eq!(image.width, 360);
    assert_eq!(image.height, 240);
}
