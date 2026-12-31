use trit_ui::{Input, Key};
use trit_viz::{
    CameraController, CameraRig, ClipPlane, ColorMapPreset, FeatureGate, Lighting, LineBatch, Mesh,
    Modifiers, PointBatch, Projection, RenderOptions, Scene3D, Vertex3, ViewPreset, Volume,
    VolumeShading, clip_scene, controller_clip, face_normals, shade_mesh, vertex_normals,
};

fn square_mesh() -> Mesh {
    let vertices = vec![
        Vertex3::new([0.0, 0.0, 0.0], [200, 100, 50, 180]),
        Vertex3::new([1.0, 0.0, 0.0], [200, 100, 50, 180]),
        Vertex3::new([1.0, 1.0, 0.0], [200, 100, 50, 180]),
        Vertex3::new([0.0, 1.0, 0.0], [200, 100, 50, 180]),
    ];
    Mesh::new(vertices, vec![0, 1, 2, 0, 2, 3]).expect("square mesh")
}

fn base_scene() -> Scene3D {
    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        6.0,
        30.0,
        20.0,
        Projection::Perspective {
            fov_y_deg: 40.0,
            near: 0.1,
            far: 40.0,
        },
    )
    .expect("rig")
    .camera()
    .expect("camera");
    let mut scene = Scene3D::new(240, 180, camera).expect("scene");
    scene.background = [10, 14, 22, 255];
    scene
        .add_points(PointBatch::new(
            vec![
                Vertex3::new([-1.0, 0.0, 0.0], [255, 0, 0, 255]),
                Vertex3::new([1.0, 0.0, 0.0], [0, 255, 0, 255]),
            ],
            3,
        ))
        .add_lines(
            LineBatch::new(
                vec![
                    Vertex3::new([-2.0, 0.0, 0.0], [255, 255, 255, 255]),
                    Vertex3::new([2.0, 0.0, 0.0], [255, 255, 255, 255]),
                ],
                vec![0, 1],
                2,
            )
            .expect("line batch"),
        )
        .add_mesh(square_mesh());
    scene
}

#[test]
fn normals_and_shading_obey_lighting_and_smoothness() {
    let mesh = square_mesh();
    let face = face_normals(&mesh).expect("face normals");
    assert_eq!(face.len(), 2);
    for normal in &face {
        assert!((normal[2] - 1.0).abs() < 1e-12);
    }
    let smooth = vertex_normals(&mesh).expect("vertex normals");
    assert_eq!(smooth.len(), 4);
    for normal in &smooth {
        let length = (normal[0].powi(2) + normal[1].powi(2) + normal[2].powi(2)).sqrt();
        assert!((length - 1.0).abs() < 1e-12);
        assert!((normal[2] - 1.0).abs() < 1e-12);
    }

    let light = Lighting::new([0.0, 0.0, 1.0], 0.2, 0.8).expect("light");
    let smooth_mesh = shade_mesh(&mesh, &light, true).expect("smooth");
    assert_eq!(smooth_mesh.vertices.len(), 4);
    assert_eq!(smooth_mesh.indices, mesh.indices);
    for vertex in &smooth_mesh.vertices {
        assert_eq!(vertex.color, [200, 100, 50, 180]);
    }
    let flat_mesh = shade_mesh(&mesh, &light, false).expect("flat");
    assert_eq!(flat_mesh.vertices.len(), 6);
    assert_eq!(flat_mesh.indices.len(), 6);

    let back_light = Lighting::new([0.0, 0.0, -1.0], 0.2, 0.8)
        .expect("back light")
        .with_two_sided(false);
    let one_sided = shade_mesh(&mesh, &back_light, true).expect("one sided");
    assert_eq!(one_sided.vertices[0].color, [40, 20, 10, 180]);
    let two_sided = shade_mesh(&mesh, &back_light.with_two_sided(true), true).expect("two sided");
    assert_eq!(two_sided.vertices[0].color, [200, 100, 50, 180]);
    assert!(Lighting::new([0.0; 3], 0.2, 0.8).is_err());
    assert!(Lighting::new([1.0, 0.0, 0.0], -0.1, 0.5).is_err());
}

#[test]
fn volume_shading_adds_light_to_isosurface() {
    let dims = [7, 7, 7];
    let mut values = Vec::with_capacity(dims[0] * dims[1] * dims[2]);
    for z in 0..7 {
        for y in 0..7 {
            for x in 0..7 {
                let px = -1.2 + 0.4 * x as f64;
                let py = -1.2 + 0.4 * y as f64;
                let pz = -1.2 + 0.4 * z as f64;
                values.push((px * px + py * py + pz * pz).sqrt() - 0.75);
            }
        }
    }
    let volume = Volume::new(dims, values, [-1.2; 3], [0.4; 3]).expect("volume");
    let light = Lighting::new([0.3, 0.8, 0.5], 0.25, 0.75).expect("light");
    let shaded = volume
        .shaded_isosurface(0.0, &ColorMapPreset::Viridis.build(), &light, true)
        .expect("shaded isosurface");
    assert!(!shaded.vertices.is_empty());
    assert_eq!(shaded.indices.len() % 3, 0);
    assert!(
        shaded
            .vertices
            .iter()
            .all(|vertex| vertex.position.iter().all(|value| value.is_finite()))
    );
}

#[test]
fn clip_plane_clips_points_lines_and_triangles() {
    let scene = base_scene();
    let plane = ClipPlane::new([1.0, 0.0, 0.0], [0.0, 0.0, 0.0]).expect("plane");
    assert_eq!(plane.normal(), [1.0, 0.0, 0.0]);
    assert_eq!(plane.signed_distance([2.0, 0.0, 0.0]), 2.0);
    assert_eq!(plane.signed_distance([-2.0, 0.0, 0.0]), -2.0);
    let clipped = clip_scene(&scene, &plane).expect("clipped");
    let point_count: usize = clipped
        .points
        .iter()
        .map(|batch| batch.vertices.len())
        .sum();
    assert_eq!(point_count, 1);
    assert!(
        clipped
            .points
            .iter()
            .flat_map(|batch| &batch.vertices)
            .all(|vertex| vertex.position[0] >= 0.0)
    );
    assert_eq!(clipped.lines.len(), 1);
    let line = &clipped.lines[0];
    assert_eq!(line.indices, vec![0, 1]);
    assert!(line.vertices[0].position[0].abs() < 1e-12);
    assert!((line.vertices[1].position[0] - 2.0).abs() < 1e-12);
    assert_eq!(clipped.meshes.len(), 1);
    let mesh = &clipped.meshes[0];
    assert!(!mesh.vertices.is_empty());
    assert!(mesh.indices.len() >= 3);
    assert!(
        mesh.vertices
            .iter()
            .all(|vertex| vertex.position[0] >= -1e-12)
    );
    assert!(mesh.vertices.iter().all(|vertex| vertex.color[3] == 180));

    let outside = ClipPlane::from_offset([1.0, 0.0, 0.0], -100.0).expect("outside plane");
    let empty = clip_scene(&scene, &outside).expect("empty clip");
    assert!(empty.points.iter().all(|batch| batch.vertices.is_empty()));
    assert!(empty.lines.iter().all(|batch| batch.vertices.is_empty()));
    assert!(empty.meshes.iter().all(|mesh| mesh.vertices.is_empty()));
    assert!(ClipPlane::new([0.0; 3], [0.0; 3]).is_err());
    assert!(ClipPlane::new([1.0, 0.0, 0.0], [f64::NAN, 0.0, 0.0]).is_err());
    assert!(ClipPlane::from_offset([1.0, 0.0, 0.0], f64::INFINITY).is_err());
}

#[test]
fn camera_controller_maps_pointer_scroll_presets_and_keys() {
    let projection = Projection::Perspective {
        fov_y_deg: 40.0,
        near: 0.1,
        far: 40.0,
    };
    let initial = CameraRig::new([0.0, 0.0, 0.0], 6.0, 30.0, 20.0, projection).expect("rig");
    let mut controller = CameraController::new(initial, 640, 480).expect("controller");
    assert_eq!(controller.rig(), &initial);
    assert!(controller.camera().is_ok());
    assert!(CameraController::new(initial, 0, 480).is_err());

    controller.pointer_down(100, 100);
    let moved = controller
        .pointer_move(110, 100, Modifiers::default())
        .expect("orbit");
    assert!(moved);
    assert!((controller.rig().yaw_deg() - 25.5).abs() < 1e-9);
    assert!(
        controller
            .pointer_move(120, 110, Modifiers::default())
            .expect("orbit 2")
    );
    assert!((controller.rig().pitch_deg() - (20.0 - 4.5)).abs() < 1e-9);
    controller.pointer_up();
    assert!(
        !controller
            .pointer_move(130, 110, Modifiers::default())
            .expect("after up")
    );

    controller.pointer_down(100, 100);
    let shifted = controller
        .pointer_move(
            110,
            100,
            Modifiers {
                shift: true,
                alt: false,
                control: false,
            },
        )
        .expect("pan");
    assert!(shifted);
    assert!(controller.rig().target().length() > 1e-6);
    controller.pointer_up();

    let before_scroll = controller.rig().distance();
    controller.scroll(1.0).expect("zoom in");
    assert!(controller.rig().distance() < before_scroll);
    controller.scroll(-1.0).expect("zoom out");
    assert!((controller.rig().distance() - before_scroll).abs() < 1e-9);

    controller
        .set_preset(ViewPreset::Right)
        .expect("right preset");
    assert!((controller.rig().yaw_deg() - 90.0).abs() < 1e-9);
    assert!((controller.rig().pitch_deg()).abs() < 1e-9);
    controller.set_preset(ViewPreset::Top).expect("top preset");
    assert!((controller.rig().pitch_deg() - 89.9).abs() < 1e-9);
    assert!(controller.camera().is_ok());
    controller
        .set_preset(ViewPreset::Front)
        .expect("front preset");
    assert_eq!(controller.cycle_view().expect("cycle"), ViewPreset::Right);
    assert_eq!(ViewPreset::Isometric.next(), ViewPreset::Front);
    assert_eq!(ViewPreset::Front.name(), "front");

    let before_projection = controller.rig().camera().expect("camera").projection();
    controller.toggle_projection().expect("toggle");
    let orthographic = controller.rig().camera().expect("camera").projection();
    match orthographic {
        Projection::Orthographic { half_height, .. } => {
            let expected = controller.rig().distance() * (40.0_f64 * 0.5).to_radians().tan();
            assert!((half_height - expected).abs() < 1e-9);
        }
        other => panic!("expected orthographic, got {other:?}"),
    }
    controller.toggle_projection().expect("toggle back");
    assert!(matches!(
        controller.rig().camera().expect("camera").projection(),
        Projection::Perspective { fov_y_deg, .. } if (fov_y_deg - 45.0).abs() < 1e-9
    ));
    assert_ne!(
        before_projection,
        controller.rig().camera().expect("camera").projection()
    );

    assert!(
        controller
            .handle_input(Input::Down(50, 60), Modifiers::default())
            .expect("down")
    );
    assert!(
        controller
            .handle_input(Input::Move(55, 60), Modifiers::default())
            .expect("move")
    );
    assert!(
        controller
            .handle_input(Input::Up(55, 60), Modifiers::default())
            .expect("up")
    );
    assert!(
        !controller
            .handle_input(Input::Leave, Modifiers::default())
            .expect("leave")
    );
    assert!(
        controller
            .handle_input(Input::Key(Key::Tab), Modifiers::default())
            .expect("tab")
    );
    assert!(
        controller
            .handle_input(Input::Key(Key::Enter), Modifiers::default())
            .expect("enter")
    );
    assert!(
        controller
            .handle_input(Input::Key(Key::Escape), Modifiers::default())
            .expect("escape")
    );
    assert_eq!(controller.rig(), &initial);
    assert!(
        !controller
            .handle_input(Input::Key(Key::Space), Modifiers::default())
            .expect("space")
    );
    assert!(controller.set_viewport(320, 240).is_ok());
    assert!(controller.set_viewport(0, 240).is_err());
}

#[test]
fn camera_controller_and_feature_gate_apply_clip_and_camera() {
    let scene = base_scene();
    let projection = Projection::Perspective {
        fov_y_deg: 40.0,
        near: 0.1,
        far: 40.0,
    };
    let rig = CameraRig::new([0.0, 0.0, 0.0], 6.0, 45.0, 25.0, projection).expect("rig");
    let mut controller = CameraController::new(rig, 240, 180).expect("controller");
    let plane = ClipPlane::new([1.0, 0.0, 0.0], [0.0, 0.0, 0.0]).expect("plane");
    controller.set_clip_plane(Some(plane));
    assert_eq!(controller.clip_plane(), Some(plane));
    let clipped = controller_clip(&scene, &controller).expect("controller clip");
    assert_eq!(clipped.width, 240);
    assert_eq!(clipped.camera, controller.camera().expect("camera"));
    let point_count: usize = clipped
        .points
        .iter()
        .map(|batch| batch.vertices.len())
        .sum();
    assert_eq!(point_count, 1);

    let gate = FeatureGate::new(&scene)
        .expect("gate")
        .with_options(RenderOptions::new().with_antialias(trit_viz::Antialias::Supersample2))
        .with_clip_plane(Some(plane));
    assert_eq!(gate.clip_plane(), Some(plane));
    assert_eq!(gate.options().antialias, trit_viz::Antialias::Supersample2);
    assert!(gate.scene_camera().is_ok());
    let before = scene.clone();
    let prepared = gate.apply_scene(&scene).expect("apply");
    assert_eq!(scene, before, "FeatureGate must not mutate the input scene");
    assert_eq!(prepared.camera, gate.scene_camera().expect("camera"));
    let point_count: usize = prepared
        .points
        .iter()
        .map(|batch| batch.vertices.len())
        .sum();
    assert_eq!(point_count, 1);
    let image = gate.render(&scene).expect("render");
    assert_eq!((image.width, image.height), (240, 180));

    let mut gate = gate;
    gate.rig_mut().orbit(10.0, 0.0).expect("orbit");
    gate.set_clip_plane(None);
    assert!(gate.clip_plane().is_none());
    let image_without_clip = gate.render(&scene).expect("render no clip");
    assert_ne!(image.rgba, image_without_clip.rgba);
    assert!(
        matches!(gate.apply_scene(&scene), Ok(value) if value.points.iter().map(|b| b.vertices.len()).sum::<usize>() == 2)
    );

    let bad = FeatureGate::new(&scene).expect("gate");
    let mut broken = scene.clone();
    broken.camera = scene.camera;
    broken.width = 0;
    assert!(FeatureGate::new(&broken).is_err());
    assert!(bad.render(&broken).is_err());
}
