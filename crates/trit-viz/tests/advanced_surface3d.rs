use trit_viz::{
    Camera, ColorMap, Font, Lighting, Plot3D, Scene3D, Surface3D, TextStyle, Volume, face_normals,
    parse_npy,
};

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn npy_f64(shape: &[usize], values: &[f64]) -> Vec<u8> {
    let shape_text = shape
        .iter()
        .map(usize::to_string)
        .collect::<Vec<_>>()
        .join(", ");
    let mut header =
        format!("{{'descr': '<f8', 'fortran_order': False, 'shape': ({shape_text},), }}")
            .into_bytes();
    while (header.len() + 1) % 64 != 0 {
        header.push(b' ');
    }
    header.push(b'\n');
    let mut bytes = b"\x93NUMPY\x01\x00".to_vec();
    bytes.extend_from_slice(&(header.len() as u16).to_le_bytes());
    bytes.extend_from_slice(&header);
    for value in values {
        bytes.extend_from_slice(&value.to_le_bytes());
    }
    bytes
}

fn camera() -> Camera {
    Camera::orthographic(
        [3.2, 2.8, 4.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        2.1,
        0.1,
        30.0,
    )
    .expect("camera")
}

fn frame(width: u16, height: u16) -> Plot3D {
    let scene = Scene3D::new(width, height, camera()).expect("scene");
    Plot3D::new(scene).expect("plot3d")
}

#[test]
fn surface3d_validates_grid_bounds_and_ranges() {
    let surface = Surface3D::new(
        vec![0.0, 1.0, 2.0],
        vec![10.0, 20.0],
        vec![0.0, 1.0, 2.0, 3.0, 4.0, 5.0],
    )
    .expect("surface");
    assert_eq!(
        surface.bounds().expect("bounds"),
        ([0.0, 0.0, 10.0], [2.0, 5.0, 20.0])
    );
    assert_eq!(surface.value_range().expect("range"), (0.0, 5.0));

    let flat = Surface3D::new(vec![0.0, 1.0], vec![0.0, 1.0], vec![2.0; 4]).expect("flat");
    assert_eq!(flat.value_range().expect("flat range"), (1.5, 2.5));
    let zero = Surface3D::new(vec![0.0, 1.0], vec![0.0, 1.0], vec![0.0; 4]).expect("zero");
    assert_eq!(zero.value_range().expect("zero range"), (-1.0, 1.0));

    assert!(Surface3D::new(vec![0.0], vec![0.0, 1.0], vec![0.0; 2]).is_err());
    assert!(Surface3D::new(vec![0.0, 1.0], vec![0.0], vec![0.0; 2]).is_err());
    assert!(Surface3D::new(vec![0.0, 0.0], vec![0.0, 1.0], vec![0.0; 4]).is_err());
    assert!(Surface3D::new(vec![0.0, f64::NAN], vec![0.0, 1.0], vec![0.0; 4]).is_err());
    assert!(Surface3D::new(vec![0.0, 1.0], vec![0.0, 1.0], vec![0.0; 3]).is_err());
    assert!(
        Surface3D::new(
            vec![0.0, 1.0],
            vec![0.0, 1.0],
            vec![0.0, 0.0, 0.0, f64::INFINITY]
        )
        .is_err()
    );

    let valid = Surface3D::new(vec![0.0, 1.0], vec![0.0, 1.0], vec![0.0; 4]).expect("surface");
    assert!(valid.clone().with_range(1.0, 1.0).is_err());
    assert!(valid.clone().with_range(f64::NAN, 1.0).is_err());
    assert_eq!(
        valid
            .with_range(-2.0, 2.0)
            .expect("range")
            .value_range()
            .expect("range"),
        (-2.0, 2.0)
    );
}

#[test]
fn surface3d_from_fn_and_npy_build_row_major_grids() {
    let sampled = Surface3D::from_fn((0.0, 2.0), (0.0, 1.0), 3, 2, |x, y| 2.0 * x + 10.0 * y)
        .expect("sampled surface");
    assert_eq!(sampled.x, vec![0.0, 1.0, 2.0]);
    assert_eq!(sampled.y, vec![0.0, 1.0]);
    assert_eq!(sampled.height, vec![0.0, 2.0, 4.0, 10.0, 12.0, 14.0]);
    assert!(Surface3D::from_fn((1.0, 1.0), (0.0, 1.0), 2, 2, |_, _| 0.0).is_err());
    assert!(Surface3D::from_fn((0.0, 1.0), (0.0, 1.0), 1, 2, |_, _| 0.0).is_err());

    let array = parse_npy(&npy_f64(&[2, 3], &[1.0, 2.0, 3.0, 4.0, 5.0, 6.0])).expect("npy");
    let surface = Surface3D::from_npy(&array).expect("surface from npy");
    assert_eq!(surface.x, vec![0.0, 1.0, 2.0]);
    assert_eq!(surface.y, vec![0.0, 1.0]);
    assert_eq!(surface.height, vec![1.0, 2.0, 3.0, 4.0, 5.0, 6.0]);

    let line = parse_npy(&npy_f64(&[4], &[1.0, 2.0, 3.0, 4.0])).expect("1d npy");
    assert!(Surface3D::from_npy(&line).is_err());
    let cube = parse_npy(&npy_f64(&[2, 2, 2], &[0.0; 8])).expect("3d npy");
    assert!(Surface3D::from_npy(&cube).is_err());
}

#[test]
fn surface3d_mesh_uses_height_colors_and_upward_winding() {
    let surface = Surface3D::new(vec![0.0, 1.0], vec![2.0, 3.0], vec![0.0, 1.0, 0.0, 1.0])
        .expect("surface")
        .with_color_map(ColorMap::grayscale())
        .with_range(0.0, 1.0)
        .expect("range");
    let mesh = surface.mesh().expect("mesh");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.indices, vec![0, 2, 1, 1, 2, 3]);
    assert_eq!(mesh.vertices[0].position, [0.0, 0.0, 2.0]);
    assert_eq!(mesh.vertices[1].position, [1.0, 1.0, 2.0]);
    assert_eq!(mesh.vertices[2].position, [0.0, 0.0, 3.0]);
    assert_eq!(mesh.vertices[3].position, [1.0, 1.0, 3.0]);
    assert_eq!(mesh.vertices[0].color, [0, 0, 0, 255]);
    assert_eq!(mesh.vertices[1].color, [255, 255, 255, 255]);
    for normal in face_normals(&mesh).expect("normals") {
        assert!(normal[1] > 0.0, "surface triangle must face +Y: {normal:?}");
    }
}

#[test]
fn plot3d_surface_auto_axes_colorbar_and_lighting_render() {
    let surface = Surface3D::from_fn((-1.0, 1.0), (-1.0, 1.0), 25, 25, |x, y| {
        0.55 * (2.0 * x).sin() * (2.0 * y).cos() - 0.15 * (x * x + y * y)
    })
    .expect("surface")
    .with_color_map(ColorMap::viridis())
    .with_range(-0.8, 0.8)
    .expect("range");
    let bounds = surface.bounds().expect("bounds");
    let plot = frame(240, 180)
        .with_surface(surface)
        .expect("surface")
        .with_auto_axes(["X", "Y", "Z"])
        .expect("axes")
        .with_colorbar(true)
        .with_lighting(Lighting::default())
        .with_legend_entry([255, 220, 120, 255], "surface");
    assert_eq!(plot.color_range, Some((-0.8, 0.8)));
    let axes = plot.axes.as_ref().expect("axes were generated");
    for axis in 0..3 {
        assert!(axes.min()[axis] < bounds.0[axis]);
        assert!(axes.max()[axis] > bounds.1[axis]);
    }
    let image = plot
        .render(&fixture_font(), &TextStyle::new(12, [235, 240, 250, 255]))
        .expect("render");
    assert_eq!((image.width, image.height), (240, 180));
    let background = plot.background;
    let painted = image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| **pixel != background)
        .count();
    assert!(
        painted > 2_000,
        "surface plot rendered only {painted} pixels"
    );
}

#[test]
fn plot3d_points_curves_and_auto_axes_validate_inputs() {
    let plot = frame(96, 72)
        .with_points(&[[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]], [255, 80, 80, 255], 2)
        .expect("points")
        .with_curve(&[[0.0, 0.0, 0.0], [2.0, 1.0, 0.0]], [80, 255, 120, 255], 2)
        .expect("curve")
        .with_auto_axes(["X", "Y", "Z"])
        .expect("axes");
    assert_eq!(plot.scene.points.len(), 1);
    assert_eq!(plot.scene.points[0].vertices.len(), 2);
    assert_eq!(plot.scene.lines.len(), 1);
    assert_eq!(plot.scene.lines[0].indices, vec![0, 1]);
    let axes = plot.axes.as_ref().expect("axes");
    assert!(axes.min()[0] < 0.0 && axes.max()[0] > 2.0);
    assert!(axes.min()[1] < 0.0 && axes.max()[1] > 2.0);
    assert!(axes.min()[2] < 0.0 && axes.max()[2] > 3.0);

    let single = frame(48, 48)
        .with_points(&[[5.0, 5.0, 5.0]], [255, 255, 255, 255], 1)
        .expect("single point")
        .with_auto_axes(["X", "Y", "Z"])
        .expect("constant bounds expand");
    let axes = single.axes.as_ref().expect("axes");
    for axis in 0..3 {
        assert!(axes.min()[axis] < 5.0 && axes.max()[axis] > 5.0);
    }

    assert!(frame(48, 48).with_auto_axes(["X", "Y", "Z"]).is_err());
    assert!(frame(48, 48).with_points(&[], [0, 0, 0, 255], 1).is_err());
    assert!(
        frame(48, 48)
            .with_points(&[[0.0; 3]], [0, 0, 0, 255], 0)
            .is_err()
    );
    assert!(
        frame(48, 48)
            .with_points(&[[0.0, f64::NAN, 0.0]], [0, 0, 0, 255], 1)
            .is_err()
    );
    assert!(
        frame(48, 48)
            .with_curve(&[[0.0; 3]], [0, 0, 0, 255], 1)
            .is_err()
    );
    assert!(
        frame(48, 48)
            .with_curve(&[[0.0; 3], [1.0, 0.0, 0.0]], [0, 0, 0, 255], 0)
            .is_err()
    );
    assert!(
        frame(48, 48)
            .with_curve(
                &[[0.0, 0.0, 0.0], [1.0, f64::INFINITY, 0.0]],
                [0, 0, 0, 255],
                1
            )
            .is_err()
    );
}

#[test]
fn plot3d_auto_axes_include_volume_extent() {
    let volume =
        Volume::new([2, 2, 2], vec![0.0; 8], [10.0, 20.0, 30.0], [2.0, 2.0, 2.0]).expect("volume");
    let plot = Plot3D::new_volume(volume, 64, 64, camera())
        .expect("plot")
        .with_auto_axes(["x", "y", "z"])
        .expect("axes");
    let axes = plot.axes.as_ref().expect("axes");
    for axis in 0..3 {
        assert!(axes.min()[axis] < [10.0, 20.0, 30.0][axis]);
        assert!(axes.max()[axis] > [12.0, 22.0, 32.0][axis]);
    }
}
