use trit_viz::{
    Antialias, CameraRig, ClipPlane, FeatureGate, Lighting, LineBatch, Mesh, PointBatch,
    Projection, RenderOptions, Scene3D, Vertex3, encode_png, shade_mesh,
};

fn fnv1a(bytes: &[u8]) -> u64 {
    let mut hash = 14_695_981_039_346_656_037_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(1_099_511_628_211);
    }
    hash
}

fn regression_scene() -> Scene3D {
    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        4.2,
        35.0,
        25.0,
        Projection::Perspective {
            fov_y_deg: 42.0,
            near: 0.1,
            far: 30.0,
        },
    )
    .expect("rig")
    .camera()
    .expect("camera");
    let mut scene = Scene3D::new(96, 64, camera).expect("scene");
    scene.background = [8, 12, 20, 255];

    let positions = [
        [1.1, 0.0, 0.0],
        [-1.1, 0.0, 0.0],
        [0.0, 1.2, 0.0],
        [0.0, -1.0, 0.0],
        [0.0, 0.0, 1.0],
        [0.0, 0.0, -1.0],
    ];
    let colors = [
        [255, 80, 80, 255],
        [80, 220, 120, 255],
        [80, 140, 255, 255],
        [255, 200, 70, 255],
        [230, 110, 255, 255],
        [90, 230, 230, 255],
    ];
    let vertices = positions
        .into_iter()
        .zip(colors)
        .map(|(position, color)| Vertex3::new(position, color))
        .collect();
    let indices = vec![
        0, 2, 4, 2, 1, 4, 1, 3, 4, 3, 0, 4, 2, 0, 5, 1, 2, 5, 3, 1, 5, 0, 3, 5,
    ];
    let mesh = Mesh::new(vertices, indices).expect("octahedron");
    let light = Lighting::new([0.5, 0.8, 0.7], 0.25, 0.75).expect("light");
    let shaded = shade_mesh(&mesh, &light, false).expect("shaded mesh");
    scene.add_mesh(shaded);
    scene.add_lines(
        LineBatch::new(
            vec![
                Vertex3::new([-1.5, -1.0, -0.5], [200, 210, 230, 255]),
                Vertex3::new([1.5, 1.0, 0.5], [200, 210, 230, 255]),
            ],
            vec![0, 1],
            1,
        )
        .expect("line"),
    );
    scene.add_points(PointBatch::new(
        vec![
            Vertex3::new([-1.2, 0.8, 0.4], [255, 255, 255, 255]),
            Vertex3::new([1.2, -0.7, 0.5], [255, 240, 120, 255]),
        ],
        2,
    ));
    scene
}

#[test]
fn cross_platform_cpu_raster_checksum_is_stable() {
    let scene = regression_scene();
    let image = RenderOptions::new()
        .with_antialias(Antialias::Supersample2)
        .with_backface_culling(false)
        .render(&scene)
        .expect("render");
    assert_eq!((image.width, image.height), (96, 64));
    assert_eq!(fnv1a(&image.rgba), 13_234_868_401_561_995_261);
    let png = encode_png(&image).expect("png");
    assert_eq!(fnv1a(&png), 8_303_463_078_511_819_102);
}

#[test]
fn feature_gate_regression_checksum_and_clipping_are_stable() {
    let scene = regression_scene();
    let plane = ClipPlane::new([1.0, 0.0, 0.0], [0.0, 0.0, 0.0]).expect("plane");
    let gate = FeatureGate::new(&scene)
        .expect("gate")
        .with_options(RenderOptions::new().with_antialias(Antialias::None))
        .with_clip_plane(Some(plane));
    let image = gate.render(&scene).expect("gate render");
    assert_eq!(fnv1a(&image.rgba), 15_549_399_042_419_707_044);
    let extracted: Vec<[f64; 3]> = gate
        .apply_scene(&scene)
        .expect("apply")
        .meshes
        .iter()
        .flat_map(|mesh| &mesh.vertices)
        .map(|vertex| vertex.position)
        .collect();
    assert!(!extracted.is_empty());
    assert!(extracted.iter().all(|position| position[0] >= -1e-12));
}
