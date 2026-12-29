use trit_viz::{Camera, Error, Mat4, Vec3};
fn assert_close(actual: f64, expected: f64) {
    assert!(
        (actual - expected).abs() < 1e-12,
        "expected {expected}, got {actual}"
    );
}
#[test]
fn orthographic_projects_known_world_points() {
    let camera = Camera::orthographic(
        [0.0, 0.0, 5.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        2.0,
        1.0,
        11.0,
    )
    .expect("valid orthographic camera");
    let matrix = camera.view_projection(2.0);
    let origin = matrix.transform_point(Vec3::from_array([0.0, 0.0, 0.0]));
    assert_close(origin[0], 0.0);
    assert_close(origin[1], 0.0);
    assert_close(origin[2], 0.4);
    assert_close(origin[3], 1.0);
    let point = matrix.transform_point(Vec3::from_array([2.0, 1.0, 0.0]));
    assert_close(point[0] / point[3], 0.5);
    assert_close(point[1] / point[3], 0.5);
    assert_close(point[2] / point[3], 0.4);
}
#[test]
fn perspective_maps_center_and_depth_range() {
    let camera = Camera::perspective(
        [0.0, 0.0, 5.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        60.0,
        1.0,
        11.0,
    )
    .expect("valid perspective camera");
    let matrix = camera.view_projection(1.0);
    let origin = matrix.transform_point(Vec3::from_array([0.0, 0.0, 0.0]));
    assert_close(origin[0], 0.0);
    assert_close(origin[1], 0.0);
    assert_close(origin[2], 4.4);
    assert_close(origin[3], 5.0);
    let offset = matrix.transform_point(Vec3::from_array([1.0, 0.0, 0.0]));
    assert_close(offset[0] / offset[3], 3.0_f64.sqrt() / 5.0);
    let near = matrix.transform_point(Vec3::from_array([0.0, 0.0, 4.0]));
    assert_close(near[2] / near[3], 0.0);
    let far = matrix.transform_point(Vec3::from_array([0.0, 0.0, -6.0]));
    assert_close(far[2] / far[3], 1.0);
}
#[test]
fn camera_rejects_degenerate_inputs() {
    assert_eq!(
        Camera::orthographic(
            [0.0, 0.0, 1.0],
            [0.0, 0.0, 1.0],
            [0.0, 1.0, 0.0],
            1.0,
            0.1,
            10.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::orthographic(
            [0.0, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 0.0, 1.0],
            1.0,
            0.1,
            10.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::orthographic(
            [0.0, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            0.0,
            0.1,
            10.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::perspective(
            [0.0, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            0.0,
            0.1,
            10.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::perspective(
            [0.0, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            180.0,
            0.1,
            10.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::perspective(
            [0.0, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            60.0,
            5.0,
            5.0
        ),
        Err(Error::DegenerateCamera)
    );
    assert_eq!(
        Camera::orthographic(
            [f64::NAN, 0.0, 5.0],
            [0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0],
            1.0,
            0.1,
            10.0
        ),
        Err(Error::NonFinite)
    );
}
#[test]
fn vector_and_matrix_helpers_follow_right_handed_algebra() {
    let x = Vec3::new(1.0, 0.0, 0.0);
    let y = Vec3::new(0.0, 1.0, 0.0);
    let z = x.cross(y);
    assert_close(z.x, 0.0);
    assert_close(z.y, 0.0);
    assert_close(z.z, 1.0);
    let c = Vec3::new(1.0, 2.0, 3.0).cross(Vec3::new(4.0, 5.0, 6.0));
    assert_eq!(c.to_array(), [-3.0, 6.0, -3.0]);
    assert_close(Vec3::new(3.0, 4.0, 0.0).length(), 5.0);
    assert_eq!(Vec3::new(0.0, 0.0, 0.0).normalized(), None);
    let u = Vec3::new(3.0, 4.0, 0.0).normalized().expect("unit");
    assert_eq!(u.to_array(), [0.6, 0.8, 0.0]);
    let transformed = Mat4::IDENTITY.transform_homogeneous([2.0, 3.0, 4.0, 1.0]);
    assert_eq!(transformed, [2.0, 3.0, 4.0, 1.0]);
    let scaled = Mat4::from_rows([
        [2.0, 0.0, 0.0, 1.0],
        [0.0, 3.0, 0.0, 0.0],
        [0.0, 0.0, 4.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]);
    let product = Mat4::IDENTITY * scaled;
    assert_eq!(product.transform_point(x), [3.0, 0.0, 0.0, 1.0]);
}
