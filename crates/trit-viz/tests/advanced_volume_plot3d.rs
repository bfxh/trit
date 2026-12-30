use trit_viz::{
    Axes3D, Camera, ClipPlane, ColorMap, ColorMapPreset, CurveSeries, Figure, FigurePanel, Font,
    IsosurfaceOverlay, Lighting, Plot1D, Plot3D, Scene3D, TextStyle, TransferFunction,
    TransferPoint, Volume, VolumeRenderMode, VolumeRenderOptions, parse_npy, parse_nrrd, read_nrrd,
};

fn npy_3d(shape: [usize; 3], values: &[f64]) -> Vec<u8> {
    let mut header = format!(
        "{{'descr': '<f8', 'fortran_order': False, 'shape': ({}, {}, {}), }}",
        shape[0], shape[1], shape[2]
    )
    .into_bytes();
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

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn nrrd(header: &str, payload: &[u8]) -> Vec<u8> {
    let mut bytes = format!("NRRD\n{header}\n\n").into_bytes();
    bytes.extend_from_slice(payload);
    bytes
}

fn camera_ortho(center: [f64; 3], half_height: f64) -> Camera {
    Camera::orthographic(
        [center[0], center[1], center[2] + 10.0],
        center,
        [0.0, 1.0, 0.0],
        half_height,
        0.1,
        30.0,
    )
    .expect("camera")
}

fn uniform_volume(dims: [usize; 3], value: f64) -> Volume {
    Volume::new(
        dims,
        vec![value; dims[0] * dims[1] * dims[2]],
        [0.0; 3],
        [1.0; 3],
    )
    .expect("volume")
}

fn sphere_volume() -> Volume {
    let dims = [9_usize, 9, 9];
    let mut values = Vec::with_capacity(dims[0] * dims[1] * dims[2]);
    for z in 0..dims[2] {
        for y in 0..dims[1] {
            for x in 0..dims[0] {
                let dx = x as f64 - 4.0;
                let dy = y as f64 - 4.0;
                let dz = z as f64 - 4.0;
                let radius = (dx * dx + dy * dy + dz * dz).sqrt();
                values.push((1.0 - radius / 4.0).max(0.0));
            }
        }
    }
    Volume::new(dims, values, [0.0; 3], [1.0; 3]).expect("sphere volume")
}

fn non_background_pixels(image: &trit_viz::Image, background: [u8; 4]) -> usize {
    image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| **pixel != background)
        .count()
}

fn red_white_transfer() -> TransferFunction {
    TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        },
        TransferPoint {
            scalar: 1.0,
            color: [255, 0, 0, 255],
        },
    ])
    .expect("transfer")
}

#[test]
fn volume_npy_io_parses_3d_and_rejects_bad_shapes() {
    let values: Vec<f64> = (0..8).map(f64::from).collect();
    let array = parse_npy(&npy_3d([2, 2, 2], &values)).expect("npy");
    let volume = Volume::from_npy(&array).expect("3D volume");
    assert_eq!(volume.dims, [2, 2, 2]);
    assert_eq!(volume.values, values);
    assert_eq!(volume.origin, [0.0; 3]);
    assert_eq!(volume.spacing, [1.0; 3]);

    let plane = parse_npy(&{
        let mut header = b"{'descr': '<f8', 'fortran_order': False, 'shape': (2, 2), }".to_vec();
        while (header.len() + 1) % 64 != 0 {
            header.push(b' ');
        }
        header.push(b'\n');
        let mut bytes = b"\x93NUMPY\x01\x00".to_vec();
        bytes.extend_from_slice(&(header.len() as u16).to_le_bytes());
        bytes.extend_from_slice(&header);
        for value in [1.0_f64, 2.0, 3.0, 4.0] {
            bytes.extend_from_slice(&value.to_le_bytes());
        }
        bytes
    })
    .expect("2D npy");
    assert!(Volume::from_npy(&plane).is_err());

    let mut bad = values.clone();
    bad[3] = f64::NAN;
    let array = parse_npy(&npy_3d([2, 2, 2], &bad)).expect("npy with NaN");
    assert!(Volume::from_npy(&array).is_err());
}

#[test]
fn nrrd_raw_ascii_geometry_and_errors() {
    let payload: Vec<u8> = (0..8)
        .flat_map(|index| (index as f32).to_le_bytes())
        .collect();
    let header = "type: float\ndimension: 3\nsizes: 2 2 2\nendian: little\nencoding: raw\norigin: -1 0 2\nspacings: 0.5 1 2";
    let volume = parse_nrrd(&nrrd(header, &payload)).expect("raw nrrd");
    assert_eq!(volume.dims, [2, 2, 2]);
    assert_eq!(volume.origin, [-1.0, 0.0, 2.0]);
    assert_eq!(volume.spacing, [0.5, 1.0, 2.0]);
    assert_eq!(
        volume.values,
        (0..8).map(|value| value as f64).collect::<Vec<_>>()
    );

    let directions = "type: double\ndimension: 3\nsizes: 2 2 2\nencoding: ascii\nspace directions: (2,0,0) (0,3,0) (0,0,4)";
    let ascii_payload = b"0 1 2 3 4 5 6 7\n";
    let volume = parse_nrrd(&nrrd(directions, ascii_payload)).expect("ascii nrrd");
    assert_eq!(volume.spacing, [2.0, 3.0, 4.0]);
    assert_eq!(volume.values.len(), 8);

    let int_payload: Vec<u8> = [-1_i16, 0, 1, 2, 3, 4, 5, 6]
        .into_iter()
        .flat_map(i16::to_be_bytes)
        .collect();
    let big = "type: short\ndimension: 3\nsizes: 2 2 2\nendian: big\nencoding: raw";
    let volume = parse_nrrd(&nrrd(big, &int_payload)).expect("big endian nrrd");
    assert_eq!(volume.values[0], -1.0);
    assert_eq!(volume.values[7], 6.0);

    assert!(parse_nrrd(b"NOTNRRD\n\n").is_err());
    assert!(parse_nrrd(&nrrd("dimension: 2\nsizes: 2 2\nencoding: raw", &[])).is_err());
    assert!(
        parse_nrrd(&nrrd(
            "dimension: 3\ntype: float\nsizes: 2 2 2\nencoding: gzip",
            &[]
        ))
        .is_err()
    );
    assert!(
        parse_nrrd(&nrrd(
            "dimension: 3\ntype: float\nsizes: 2 2 2\nencoding: raw",
            &[0]
        ))
        .is_err()
    );
    assert!(
        parse_nrrd(&nrrd(
            "dimension: 3\ntype: float\nsizes: 2 2 2\nencoding: ascii",
            b"1 2 3"
        ))
        .is_err()
    );
    assert!(
        parse_nrrd(&nrrd(
            "dimension: 3\ntype: float\nsizes: 2 2 2\nencoding: raw\nendian: middle",
            &payload
        ))
        .is_err()
    );
    assert!(parse_nrrd(&nrrd(
        "dimension: 3\ntype: float\nsizes: 2 2 2\nencoding: raw\nspace directions: (1,1,0) (0,1,0) (0,0,1)",
        &payload
    ))
    .is_err());
    assert!(read_nrrd("this-file-does-not-exist.nrrd").is_err());
}

#[test]
fn transfer_function_and_render_options_validate() {
    let transfer = red_white_transfer();
    assert_eq!(transfer.sample(-1.0), [0, 0, 0, 0]);
    assert_eq!(transfer.sample(2.0), [255, 0, 0, 255]);
    assert_eq!(transfer.sample(f64::NAN), [0, 0, 0, 0]);
    let middle = transfer.sample(0.5);
    assert_eq!(middle, [128, 0, 0, 128]);
    let map_transfer = TransferFunction::from_color_map(&ColorMap::grayscale(), 120);
    assert_eq!(map_transfer.sample(0.0)[3], 120);
    assert_eq!(map_transfer.sample(1.0)[3], 120);

    for stops in [
        vec![TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        }],
        vec![
            TransferPoint {
                scalar: 0.5,
                color: [0, 0, 0, 0],
            },
            TransferPoint {
                scalar: 0.5,
                color: [1, 2, 3, 255],
            },
        ],
        vec![
            TransferPoint {
                scalar: -0.1,
                color: [0, 0, 0, 0],
            },
            TransferPoint {
                scalar: 1.0,
                color: [1, 2, 3, 255],
            },
        ],
    ] {
        assert!(TransferFunction::new(stops).is_err());
    }
    assert!(IsosurfaceOverlay::new(f64::INFINITY, [0, 255, 0, 255]).is_err());
    assert!(
        VolumeRenderOptions::new(transfer.clone())
            .with_range(1.0, 1.0)
            .is_err()
    );
    assert!(
        VolumeRenderOptions::new(transfer.clone())
            .with_range(f64::NAN, 1.0)
            .is_err()
    );
    assert!(
        VolumeRenderOptions::new(transfer.clone())
            .with_step(0.0)
            .is_err()
    );
    assert!(
        VolumeRenderOptions::new(transfer)
            .with_step(f64::INFINITY)
            .is_err()
    );
}

#[test]
fn volume_dvr_renders_composite_mip_transparency_and_step_limits() {
    let volume = uniform_volume([4, 4, 4], 1.0);
    let camera = camera_ortho([1.5, 1.5, 1.5], 2.5);
    let options = VolumeRenderOptions::new(red_white_transfer())
        .with_range(0.0, 1.0)
        .expect("range")
        .with_step(0.5)
        .expect("step");
    let image = volume.render_dvr(24, 24, &camera, &options).expect("dvr");
    let center = image.pixel(12, 12).expect("center pixel");
    assert!(center[0] > 240 && center[1] == 0 && center[3] == 255);
    assert_eq!(image.pixel(0, 0), Some([0, 0, 0, 255]));

    let transparent = TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        },
        TransferPoint {
            scalar: 1.0,
            color: [255, 0, 0, 0],
        },
    ])
    .expect("transparent transfer");
    let clear = volume
        .render_dvr(
            24,
            24,
            &camera,
            &VolumeRenderOptions::new(transparent)
                .with_range(0.0, 1.0)
                .expect("range"),
        )
        .expect("transparent dvr");
    assert_eq!(clear.pixel(12, 12), Some([0, 0, 0, 255]));

    let mut values = vec![0.0; 125];
    values[2 + 5 * 2 + 25 * 2] = 10.0;
    let mip_volume = Volume::new([5, 5, 5], values, [0.0; 3], [1.0; 3]).expect("mip volume");
    let gray = TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 255],
        },
        TransferPoint {
            scalar: 1.0,
            color: [255, 255, 255, 255],
        },
    ])
    .expect("gray");
    let mip = mip_volume
        .render_dvr(
            25,
            25,
            &camera_ortho([2.0, 2.0, 2.0], 2.0),
            &VolumeRenderOptions::new(gray)
                .with_mode(VolumeRenderMode::MaxIntensity)
                .with_range(0.0, 10.0)
                .expect("range")
                .with_step(0.5)
                .expect("step"),
        )
        .expect("mip");
    assert_eq!(mip.pixel(12, 12), Some([255, 255, 255, 255]));

    let tiny_step = VolumeRenderOptions::new(red_white_transfer())
        .with_range(0.0, 1.0)
        .expect("range")
        .with_step(1e-6)
        .expect("step");
    assert!(volume.render_dvr(8, 8, &camera, &tiny_step).is_err());
}

#[test]
fn volume_dvr_isosurface_lighting_and_clip_work() {
    let volume = sphere_volume();
    let camera = camera_ortho([4.0, 4.0, 4.0], 4.5);
    let clear = TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        },
        TransferPoint {
            scalar: 1.0,
            color: [0, 0, 0, 0],
        },
    ])
    .expect("clear");
    let iso = IsosurfaceOverlay::new(0.5, [0, 255, 0, 255]).expect("iso");
    let base = VolumeRenderOptions::new(clear.clone())
        .with_isosurface(iso)
        .with_step(0.5)
        .expect("step");
    let plain = volume
        .render_dvr(48, 48, &camera, &base)
        .expect("iso render");
    let center = plain.pixel(24, 24).expect("center");
    assert!(center[1] > 230 && center[0] < 20 && center[3] == 255);

    let light = Lighting::new([1.0, 0.0, 0.0], 0.3, 0.5).expect("light");
    let lit = volume
        .render_dvr(48, 48, &camera, &base.clone().with_lighting(light))
        .expect("lit iso");
    let lit_center = lit.pixel(24, 24).expect("lit center");
    assert!(lit_center[1] < 120);
    assert!(lit_center[1] < center[1]);

    let clip = ClipPlane::new([-1.0, 0.0, 0.0], [3.0, 0.0, 0.0]).expect("clip");
    let clipped = volume
        .render_dvr(48, 48, &camera, &base.clone().with_clip(clip))
        .expect("clipped iso");
    assert_eq!(clipped.pixel(24, 24), Some([0, 0, 0, 255]));

    let composite = volume
        .render_dvr(
            48,
            48,
            &camera,
            &VolumeRenderOptions::new(red_white_transfer())
                .with_range(0.0, 1.0)
                .expect("range")
                .with_lighting(light),
        )
        .expect("lit composite");
    let unlit = volume
        .render_dvr(
            48,
            48,
            &camera,
            &VolumeRenderOptions::new(red_white_transfer())
                .with_range(0.0, 1.0)
                .expect("range"),
        )
        .expect("unlit composite");
    assert_ne!(composite.rgba, unlit.rgba);
}

#[test]
fn axes_font_labels_and_plot3d_combine_everything() {
    let font = fixture_font();
    let style = TextStyle::new(12, [230, 236, 245, 255]);
    let camera = camera_ortho([2.5, 2.5, 2.5], 3.5);
    let axes = Axes3D::new([0.0, 0.0, 0.0], [5.0, 5.0, 5.0])
        .expect("axes")
        .with_labels(["x", "y", "z"]);
    let mut label_image = trit_viz::Image::new(240, 180, [0, 0, 0, 255]).expect("blank");
    let count = axes
        .draw_labels(&mut label_image, &camera, &font, &style)
        .expect("labels");
    assert!(count > 0);
    assert!(non_background_pixels(&label_image, [0, 0, 0, 255]) > 20);

    let volume = uniform_volume([6, 6, 6], 1.0);
    let plot = Plot3D::new_volume(volume.clone(), 260, 200, camera)
        .expect("plot3d")
        .with_title("TRIT-VIZ 3D")
        .with_axes(axes)
        .with_color_map(ColorMapPreset::Plasma.into())
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_colorbar(true)
        .with_legend_entry([255, 128, 0, 255], "density");
    let image = plot.render(&font, &style).expect("plot3d render");
    assert_eq!((image.width, image.height), (260, 200));
    assert!(non_background_pixels(&image, [0, 0, 0, 255]) > 1000);

    let clipped_plot = Plot3D::new_volume(volume, 160, 120, camera_ortho([2.5, 2.5, 2.5], 3.5))
        .expect("clip plot")
        .with_colorbar(false);
    let unclipped = clipped_plot.render(&font, &style).expect("unclipped");
    let clip = ClipPlane::new([-1.0, 0.0, 0.0], [2.0, 0.0, 0.0]).expect("clip");
    let clipped = clipped_plot
        .with_clip(clip)
        .render(&font, &style)
        .expect("clipped");
    assert!(
        non_background_pixels(&clipped, [0, 0, 0, 255])
            < non_background_pixels(&unclipped, [0, 0, 0, 255])
    );

    let empty_scene = Scene3D::new(64, 64, camera).expect("scene");
    let missing_range = Plot3D::new(empty_scene).expect("plot").with_colorbar(true);
    assert!(missing_range.render(&font, &style).is_err());
}

#[test]
fn volume_dvr_step_size_and_camera_clipping_are_consistent() {
    let volume = uniform_volume([4, 4, 4], 1.0);
    let camera = camera_ortho([1.5, 1.5, 1.5], 2.5);
    let transfer = TransferFunction::new(vec![
        TransferPoint {
            scalar: 0.0,
            color: [0, 0, 0, 0],
        },
        TransferPoint {
            scalar: 1.0,
            color: [255, 0, 0, 100],
        },
    ])
    .expect("transfer");
    let make = |step: f64| {
        volume
            .render_dvr(
                24,
                24,
                &camera,
                &VolumeRenderOptions::new(transfer.clone())
                    .with_range(0.0, 1.0)
                    .expect("range")
                    .with_step(step)
                    .expect("step"),
            )
            .expect("dvr")
    };
    let fine = make(0.25).pixel(12, 12).expect("fine center");
    let coarse = make(0.5).pixel(12, 12).expect("coarse center");
    for channel in 0..4 {
        assert!(
            (i32::from(fine[channel]) - i32::from(coarse[channel])).abs() <= 6,
            "step size changed opacity too much: fine={fine:?} coarse={coarse:?}"
        );
    }

    let slab = Volume::new([2, 2, 2], vec![1.0; 8], [0.0, 0.0, 5.0], [1.0; 3]).expect("slab");
    let options = VolumeRenderOptions::new(red_white_transfer())
        .with_range(0.0, 1.0)
        .expect("range");
    let clipped_near = Camera::orthographic(
        [0.5, 0.5, 10.0],
        [0.5, 0.5, 0.0],
        [0.0, 1.0, 0.0],
        1.0,
        6.0,
        20.0,
    )
    .expect("near camera");
    let image = slab
        .render_dvr(16, 16, &clipped_near, &options)
        .expect("near clip render");
    assert_eq!(image.pixel(8, 8), Some([0, 0, 0, 255]));
    let clipped_far = Camera::orthographic(
        [0.5, 0.5, 10.0],
        [0.5, 0.5, 0.0],
        [0.0, 1.0, 0.0],
        1.0,
        0.1,
        3.0,
    )
    .expect("far camera");
    let image = slab
        .render_dvr(16, 16, &clipped_far, &options)
        .expect("far clip render");
    assert_eq!(image.pixel(8, 8), Some([0, 0, 0, 255]));

    let visible = Camera::orthographic(
        [0.5, 0.5, 10.0],
        [0.5, 0.5, 0.0],
        [0.0, 1.0, 0.0],
        1.0,
        0.1,
        20.0,
    )
    .expect("visible camera");
    let image = slab
        .render_dvr(16, 16, &visible, &options)
        .expect("visible render");
    let center = image.pixel(8, 8).expect("visible center");
    assert!(center[0] > 240 && center[1] == 0 && center[3] == 255);

    let perspective = Camera::perspective(
        [0.5, 0.5, 10.0],
        [0.5, 0.5, 5.5],
        [0.0, 1.0, 0.0],
        45.0,
        0.1,
        20.0,
    )
    .expect("perspective");
    let image = slab
        .render_dvr(24, 24, &perspective, &options)
        .expect("perspective render");
    let center = image.pixel(12, 12).expect("perspective center");
    assert!(center[0] > 240 && center[3] == 255);
}

#[test]
fn figure_renders_plot3d_panel_with_true_type_label() {
    let font = fixture_font();
    let style = TextStyle::new(12, [230, 236, 245, 255]);
    let volume = uniform_volume([5, 5, 5], 1.0);
    let camera = camera_ortho([2.0, 2.0, 2.0], 3.0);
    let plot3d = Plot3D::new_volume(volume, 240, 180, camera)
        .expect("plot3d")
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_colorbar(false);
    let x: Vec<f64> = (0..16).map(f64::from).collect();
    let y: Vec<f64> = x.iter().map(|value| value.sin()).collect();
    let curve = Plot1D::new(240, 180)
        .with_title("curve")
        .with_series(CurveSeries::line(x, y, [86, 180, 255, 255]).expect("series"));
    let figure = Figure::new(520, 220, 1, 2)
        .expect("figure")
        .with_title("2D + 3D")
        .with_panel(FigurePanel::curve(curve).with_label("(a)"))
        .with_panel(FigurePanel::plot3d(plot3d).with_label("(b)"));
    let image = figure.render(&font, &style).expect("figure render");
    assert_eq!((image.width, image.height), (520, 220));
    assert!(non_background_pixels(&image, [16, 20, 28, 255]) > 1000);
    assert!(image.pixel(260, 110).is_some());

    let mut plot = Plot3D::new_volume(uniform_volume([4, 4, 4], 1.0), 120, 120, camera)
        .expect("plot")
        .with_colorbar(false);
    plot.width = 200;
    plot.height = 160;
    assert!(plot.render(&font, &style).is_ok());
}
