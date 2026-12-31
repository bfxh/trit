use trit_viz::{
    Camera, ColorMap, ColorMapPreset, Font, Plot3D, Scene3D, SlicePlane, TextStyle, Volume,
    VolumeRenderOptions,
};

fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}

fn linear_volume() -> Volume {
    let mut values = Vec::with_capacity(8);
    for z in 0..2 {
        for y in 0..2 {
            for x in 0..2 {
                values.push(x as f64 + 2.0 * y as f64 + 4.0 * z as f64);
            }
        }
    }
    Volume::new([2, 2, 2], values, [0.0; 3], [1.0; 3]).expect("volume")
}

fn cube_volume() -> Volume {
    let n = 4_usize;
    let mut values = Vec::with_capacity(n * n * n);
    for z in 0..n {
        for y in 0..n {
            for x in 0..n {
                values.push((x + y + z) as f64 / (3 * (n - 1)) as f64);
            }
        }
    }
    Volume::new([n, n, n], values, [0.0; 3], [1.0; 3]).expect("cube volume")
}

fn camera() -> Camera {
    Camera::orthographic(
        [6.0, 5.0, 7.0],
        [1.5, 1.5, 1.5],
        [0.0, 1.0, 0.0],
        2.6,
        0.1,
        30.0,
    )
    .expect("camera")
}

fn blank_plot(volume: Volume, width: u16, height: u16) -> Plot3D {
    let scene = Scene3D::new(width, height, camera()).expect("scene");
    Plot3D::new(scene)
        .expect("plot3d")
        .with_volume(volume, VolumeRenderOptions::default())
}

fn non_background_pixels(image: &trit_viz::Image, background: [u8; 4]) -> usize {
    let (pixels, _) = image.rgba.as_chunks::<4>();
    pixels.iter().filter(|pixel| **pixel != background).count()
}

#[test]
fn slice_plane_axis_aligned_matches_axial_slice() {
    let volume = linear_volume();
    let map = ColorMap::viridis();
    let plane = SlicePlane::new([0.5, 0.0, 0.0], [2.0, 0.0, 0.0]).expect("plane");
    assert_eq!(plane.normal, [1.0, 0.0, 0.0]);
    let mesh = plane.mesh(&volume, &map, None, [2, 2]).expect("mesh");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.indices.len(), 6);
    let expected = [
        ([0.5, 0.0, 0.0], 0.5),
        ([0.5, 1.0, 0.0], 2.5),
        ([0.5, 0.0, 1.0], 4.5),
        ([0.5, 1.0, 1.0], 6.5),
    ];
    for vertex in &mesh.vertices {
        assert!((vertex.position[0] - 0.5).abs() < 1e-12);
        let (_, value) = expected
            .iter()
            .find(|(position, _)| {
                (vertex.position[1] - position[1]).abs() < 1e-12
                    && (vertex.position[2] - position[2]).abs() < 1e-12
            })
            .expect("vertex lies on expected grid");
        assert_eq!(vertex.color, map.sample(value / 7.0));
    }
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let a = mesh.vertices[triangle[0] as usize].position;
        let b = mesh.vertices[triangle[1] as usize].position;
        let c = mesh.vertices[triangle[2] as usize].position;
        assert!(triangle_normal(a, b, c)[0] > 0.0);
    }
}

#[test]
fn slice_plane_oblique_interpolates_trilinear() {
    let volume = linear_volume();
    let map = ColorMap::viridis();
    let plane = SlicePlane::new([0.5, 0.5, 0.5], [1.0, 1.0, 1.0]).expect("plane");
    let mesh = plane.mesh(&volume, &map, None, [7, 7]).expect("mesh");
    assert!(mesh.vertices.len() > 6);
    assert_eq!(mesh.indices.len() % 3, 0);
    assert!(plane.mesh(&volume, &map, None, [7, 5]).is_ok());
    let normal = [1.0 / 3_f64.sqrt(), 1.0 / 3_f64.sqrt(), 1.0 / 3_f64.sqrt()];
    for vertex in &mesh.vertices {
        assert!(vertex.position.iter().all(|value| *value >= -1e-9));
        assert!(vertex.position.iter().all(|value| *value <= 1.0 + 1e-9));
        let relative = [
            vertex.position[0] - 0.5,
            vertex.position[1] - 0.5,
            vertex.position[2] - 0.5,
        ];
        assert!(dot(relative, normal).abs() < 1e-9);
        let scalar = vertex.position[0] + 2.0 * vertex.position[1] + 4.0 * vertex.position[2];
        let expected = map.sample((scalar / 7.0).clamp(0.0, 1.0));
        for (actual, expected) in vertex.color.iter().zip(expected) {
            assert!((*actual as i32 - expected as i32).abs() <= 1);
        }
    }
    for triangle in mesh.indices.as_chunks::<3>().0 {
        let a = mesh.vertices[triangle[0] as usize].position;
        let b = mesh.vertices[triangle[1] as usize].position;
        let c = mesh.vertices[triangle[2] as usize].position;
        assert!(dot(triangle_normal(a, b, c), normal) > 0.0);
    }

    let ranged = plane
        .mesh(&volume, &map, Some((0.0, 14.0)), [7, 7])
        .expect("ranged mesh");
    assert_ne!(mesh.vertices[0].color, ranged.vertices[0].color);
    let explicit = volume
        .slice_plane_range(&plane, &map, Some((0.0, 14.0)))
        .expect("volume range");
    let automatic = volume.slice_plane(&plane, &map).expect("volume auto");
    assert!(!automatic.vertices.is_empty());
    assert_eq!(explicit.vertices.len(), automatic.vertices.len());
    assert_ne!(explicit.vertices[0].color, automatic.vertices[0].color);
}

#[test]
fn slice_plane_validation_and_miss() {
    let volume = linear_volume();
    let map = ColorMap::viridis();
    assert!(SlicePlane::new([0.0; 3], [0.0; 3]).is_err());
    assert!(SlicePlane::new([f64::NAN, 0.0, 0.0], [1.0, 0.0, 0.0]).is_err());
    assert!(SlicePlane::new([0.0; 3], [f64::INFINITY, 0.0, 0.0]).is_err());

    let good = SlicePlane::new([0.5, 0.0, 0.0], [1.0, 0.0, 0.0]).expect("plane");
    assert!(good.mesh(&volume, &map, None, [1, 2]).is_err());
    assert!(good.mesh(&volume, &map, None, [2, 4097]).is_err());
    assert!(good.mesh(&volume, &map, Some((2.0, 2.0)), [2, 2]).is_err());
    assert!(
        good.mesh(&volume, &map, Some((0.0, f64::NAN)), [2, 2])
            .is_err()
    );

    let miss = SlicePlane::new([2.0, 0.0, 0.0], [1.0, 0.0, 0.0]).expect("plane");
    assert!(miss.mesh(&volume, &map, None, [2, 2]).is_err());
    let tangent = SlicePlane::new([1.0, 1.0, 1.0], [1.0, 1.0, 1.0]).expect("plane");
    assert!(tangent.mesh(&volume, &map, None, [2, 2]).is_err());

    let face = SlicePlane::new([1.0, 0.0, 0.0], [1.0, 0.0, 0.0]).expect("plane");
    let face_mesh = face.mesh(&volume, &map, None, [2, 2]).expect("face mesh");
    assert_eq!(face_mesh.vertices.len(), 4);

    let literal = SlicePlane {
        origin: [0.5, 0.0, 0.0],
        normal: [3.0, 0.0, 0.0],
    };
    let literal_mesh = literal.mesh(&volume, &map, None, [2, 2]).expect("literal");
    assert_eq!(literal_mesh.vertices.len(), 4);
    for vertex in &literal_mesh.vertices {
        assert!((vertex.position[0] - 0.5).abs() < 1e-12);
        assert!((0.0..=1.0).contains(&vertex.position[1]));
        assert!((0.0..=1.0).contains(&vertex.position[2]));
    }
}

#[test]
fn plot3d_with_slice_plane_renders_and_uses_color_range() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let background = [12, 14, 18, 255];
    let plane = SlicePlane::new([1.5, 1.5, 1.5], [1.0, 1.0, 0.35]).expect("plane");

    let scene = Scene3D::new(160, 120, camera()).expect("scene");
    assert!(
        Plot3D::new(scene)
            .expect("plot")
            .with_slice_plane(plane)
            .is_err()
    );

    let base = blank_plot(cube_volume(), 320, 240)
        .with_volume_rendering(false)
        .with_background(background);
    let blank = base.clone().render(&font, &style).expect("blank render");
    assert_eq!(non_background_pixels(&blank, background), 0);

    let auto = base
        .clone()
        .with_color_map(ColorMap::viridis())
        .with_slice_plane(plane)
        .expect("auto plane");
    assert_eq!(auto.scene.meshes.len(), 1);
    assert!(auto.colorbar);
    let ranged = base
        .clone()
        .with_color_map(ColorMap::viridis())
        .with_color_range(0.0, 2.0)
        .expect("range")
        .with_slice_plane(plane)
        .expect("ranged plane");
    assert_ne!(
        auto.scene.meshes[0].vertices[0].color,
        ranged.scene.meshes[0].vertices[0].color
    );
    let turbo = base
        .clone()
        .with_color_map(ColorMapPreset::Turbo.into())
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_slice_plane(plane)
        .expect("turbo plane");
    assert_ne!(
        ranged.scene.meshes[0].vertices[0].color,
        turbo.scene.meshes[0].vertices[0].color
    );
    let rendered = auto.render(&font, &style).expect("plane render");
    assert!(non_background_pixels(&rendered, background) > 0);
    assert_ne!(rendered.rgba, blank.rgba);
    let miss = SlicePlane::new([10.0, 10.0, 10.0], [1.0, 0.0, 0.0]).expect("plane");
    assert!(base.with_slice_plane(miss).is_err());
}

fn triangle_normal(a: [f64; 3], b: [f64; 3], c: [f64; 3]) -> [f64; 3] {
    let ab = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    let ac = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
    [
        ab[1] * ac[2] - ab[2] * ac[1],
        ab[2] * ac[0] - ab[0] * ac[2],
        ab[0] * ac[1] - ab[1] * ac[0],
    ]
}

fn dot(left: [f64; 3], right: [f64; 3]) -> f64 {
    left[0] * right[0] + left[1] * right[1] + left[2] * right[2]
}
