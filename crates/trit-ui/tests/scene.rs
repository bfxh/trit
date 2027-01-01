use naga::{
    ShaderStage,
    valid::{Capabilities, ValidationFlags, Validator},
};
use trit_ui::{
    gpu::SCENE_WGSL,
    scene::{Camera, Instance, Mesh, SceneError, Vertex, transform_point},
};

fn vertex(position: [f32; 3], normal: [f32; 3]) -> Vertex {
    Vertex { position, normal }
}

fn triangle() -> Mesh {
    Mesh::new(
        vec![
            vertex([-1.0, -2.0, -3.0], [0.0, 0.0, 1.0]),
            vertex([3.0, 2.0, 1.0], [0.0, 0.0, 1.0]),
            vertex([0.0, 0.0, 0.0], [0.0, 0.0, 1.0]),
        ],
        vec![0, 1, 2],
    )
    .unwrap()
}

#[test]
fn mesh_validation_and_bounds() {
    let good = vec![
        vertex([-1.0, -2.0, -3.0], [0.0, 0.0, 1.0]),
        vertex([3.0, 2.0, 1.0], [0.0, 0.0, 1.0]),
        vertex([1.0, 0.0, -1.0], [0.0, 0.0, 1.0]),
    ];
    assert_eq!(Mesh::new(vec![], vec![]), Err(SceneError::EmptyMesh));
    assert_eq!(
        Mesh::new(good.clone(), vec![]),
        Err(SceneError::BadIndexCount)
    );
    assert_eq!(
        Mesh::new(good.clone(), vec![0, 1, 2, 0]),
        Err(SceneError::BadIndexCount)
    );
    assert_eq!(
        Mesh::new(good.clone(), vec![0, 1, 3]),
        Err(SceneError::IndexOutOfBounds(2))
    );
    let mut bad = good;
    bad[1].normal[2] = f32::NAN;
    assert_eq!(
        Mesh::new(bad, vec![0, 1, 2]),
        Err(SceneError::NonFinite("vertex"))
    );
    let mesh = triangle();
    assert_eq!(mesh.center(), [1.0, 0.0, -1.0]);
    assert!((mesh.radius() - 12.0_f32.sqrt()).abs() < 1e-5);
    assert_eq!(mesh.triangle_count(), 1);
    assert_eq!(mesh.indices(), &[0, 1, 2]);
}

#[test]
fn camera_validation_projection_and_culling() {
    let camera = Camera::new([0.0, 0.0, 3.0], [0.0, 0.0, 0.0], 1.0);
    camera.validate().unwrap();
    assert!(camera.sees_sphere([0.0, 0.0, 0.0], 1.0));
    assert!(!camera.sees_sphere([0.0, 0.0, 10.0], 0.5));
    assert!(!camera.sees_sphere([0.0, 0.0, 0.0], -1.0));
    let matrix = camera.view_projection().unwrap();
    let center = transform_point(&matrix, [0.0, 0.0, 0.0]);
    assert!(center[0].abs() < 1e-5);
    assert!(center[1].abs() < 1e-5);
    assert!(center[2] > 0.0 && center[2] < center[3]);
    let behind = transform_point(&matrix, [0.0, 0.0, 4.0]);
    assert!(behind[3] < 0.0);
    assert!(matches!(
        Camera::new([0.0; 3], [0.0; 3], 1.0).validate(),
        Err(SceneError::InvalidCamera("target"))
    ));
    assert_eq!(
        camera.with_fov(0.0).validate(),
        Err(SceneError::InvalidCamera("fov"))
    );
    assert_eq!(
        Camera::new([0.0, 0.0, 3.0], [0.0; 3], 0.0).validate(),
        Err(SceneError::InvalidCamera("aspect"))
    );
    assert_eq!(
        camera.with_clip(0.0, 10.0).validate(),
        Err(SceneError::InvalidCamera("near"))
    );
    assert_eq!(
        camera.with_clip(2.0, 1.0).validate(),
        Err(SceneError::InvalidCamera("far"))
    );
    let mut parallel = camera;
    parallel.up = [0.0, 0.0, 1.0];
    assert_eq!(parallel.validate(), Err(SceneError::InvalidCamera("up")));
}

#[test]
fn instance_translation_and_shader_validate() {
    let instance = Instance::new(2, [3.0, -4.0, 5.0], [1.0, 0.5, 0.25, 1.0]);
    assert_eq!(
        transform_point(&instance.model, [1.0, 2.0, 3.0]),
        [4.0, -2.0, 8.0, 1.0]
    );
    assert_eq!(instance.mesh, 2);
    assert_eq!(instance.color, [1.0, 0.5, 0.25, 1.0]);
    let module = naga::front::wgsl::parse_str(SCENE_WGSL)
        .unwrap_or_else(|e| panic!("{}", e.emit_to_string(SCENE_WGSL)));
    Validator::new(ValidationFlags::all(), Capabilities::empty())
        .validate(&module)
        .unwrap();
    let stages: Vec<_> = module
        .entry_points
        .iter()
        .map(|entry| (entry.name.as_str(), entry.stage))
        .collect();
    assert_eq!(
        stages,
        [
            ("vs_main", ShaderStage::Vertex),
            ("fs_main", ShaderStage::Fragment)
        ]
    );
}
