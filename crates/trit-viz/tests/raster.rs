use trit_viz::{Camera, Error, Image, LineBatch, Mesh, PointBatch, Scene3D, Vertex3};

fn ortho_camera() -> Camera {
    Camera::orthographic(
        [0.0, 0.0, 5.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        1.0,
        0.1,
        10.0,
    )
    .expect("valid camera")
}

fn quad_mesh(z: f64, color: [u8; 4]) -> Mesh {
    let vertices = vec![
        Vertex3::new([-2.0, -2.0, z], color),
        Vertex3::new([2.0, -2.0, z], color),
        Vertex3::new([2.0, 2.0, z], color),
        Vertex3::new([-2.0, 2.0, z], color),
    ];
    Mesh::new(vertices, vec![0, 1, 2, 0, 2, 3]).expect("valid quad")
}

#[test]
fn point_renders_as_centered_disc() {
    let mut scene = Scene3D::new(100, 100, ortho_camera()).expect("scene");
    scene.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [255, 0, 0, 255], 1));
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(49, 49), Some([255, 0, 0, 255]));
    assert_eq!(image.pixel(50, 50), Some([255, 0, 0, 255]));
    assert_eq!(image.pixel(0, 0), Some([0, 0, 0, 255]));
}

#[test]
fn points_outside_clip_volume_are_discarded() {
    let mut scene = Scene3D::new(32, 32, ortho_camera()).expect("scene");
    scene.add_points(PointBatch::uniform(
        &[[0.0, 0.0, 9.0], [0.0, 0.0, -8.0], [4.0, 0.0, 0.0]],
        [255, 0, 0, 255],
        2,
    ));
    let image = scene.render_cpu().expect("render");
    assert!(
        image
            .rgba
            .as_chunks::<4>()
            .0
            .iter()
            .all(|pixel| *pixel == [0, 0, 0, 255])
    );
}

#[test]
fn line_crossing_near_plane_is_clipped_not_dropped() {
    let camera = Camera::perspective(
        [0.0, 0.0, 5.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        60.0,
        1.0,
        10.0,
    )
    .expect("valid camera");
    let mut scene = Scene3D::new(100, 100, camera).expect("scene");
    let line = LineBatch::segment(
        Vertex3::new([0.0, 0.0, 6.0], [255, 0, 0, 255]),
        Vertex3::new([0.0, 0.0, 0.0], [255, 0, 0, 255]),
        2,
    );
    scene.add_lines(line);
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(49, 49), Some([255, 0, 0, 255]));

    let mut hidden = Scene3D::new(100, 100, camera).expect("scene");
    hidden.add_lines(LineBatch::segment(
        Vertex3::new([0.0, 0.0, 6.0], [255, 0, 0, 255]),
        Vertex3::new([0.0, 0.0, 7.0], [255, 0, 0, 255]),
        2,
    ));
    let empty = hidden.render_cpu().expect("render");
    assert!(
        empty
            .rgba
            .as_chunks::<4>()
            .0
            .iter()
            .all(|pixel| *pixel == [0, 0, 0, 255])
    );
}

#[test]
fn long_line_is_clipped_to_viewport_edges() {
    let mut scene = Scene3D::new(100, 100, ortho_camera()).expect("scene");
    scene.add_lines(LineBatch::segment(
        Vertex3::new([-2.0, 0.0, 0.0], [0, 255, 0, 255]),
        Vertex3::new([2.0, 0.0, 0.0], [0, 255, 0, 255]),
        2,
    ));
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(0, 49), Some([0, 255, 0, 255]));
    assert_eq!(image.pixel(50, 49), Some([0, 255, 0, 255]));
    assert_eq!(image.pixel(0, 0), Some([0, 0, 0, 255]));
}

#[test]
fn depth_buffer_is_independent_of_draw_order() {
    let far = quad_mesh(0.0, [0, 0, 255, 255]);
    let near = quad_mesh(2.0, [255, 0, 0, 255]);

    let mut far_first = Scene3D::new(32, 32, ortho_camera()).expect("scene");
    far_first.add_mesh(far.clone());
    far_first.add_mesh(near.clone());
    let image_a = far_first.render_cpu().expect("render");
    assert_eq!(image_a.pixel(16, 16), Some([255, 0, 0, 255]));

    let mut near_first = Scene3D::new(32, 32, ortho_camera()).expect("scene");
    near_first.add_mesh(near);
    near_first.add_mesh(far);
    let image_b = near_first.render_cpu().expect("render");
    assert_eq!(image_b.pixel(16, 16), Some([255, 0, 0, 255]));
    assert_eq!(image_a, image_b);
}

#[test]
fn triangle_polygon_is_clipped_at_viewport_bounds() {
    let mut scene = Scene3D::new(32, 32, ortho_camera()).expect("scene");
    let vertices = vec![
        Vertex3::new([-2.0, 0.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([2.0, 0.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([0.0, 2.0, 0.0], [255, 0, 0, 255]),
    ];
    scene.add_mesh(Mesh::new(vertices, vec![0, 1, 2]).expect("valid triangle"));
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(15, 15), Some([255, 0, 0, 255]));
    assert_eq!(image.pixel(0, 0), Some([255, 0, 0, 255]));
    assert_eq!(image.pixel(0, 31), Some([0, 0, 0, 255]));
}

#[test]
fn perspective_triangle_crossing_near_plane_is_clipped() {
    let camera = Camera::perspective(
        [0.0, 0.0, 5.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        60.0,
        1.0,
        20.0,
    )
    .expect("valid camera");
    let mut scene = Scene3D::new(64, 64, camera).expect("scene");
    let vertices = vec![
        Vertex3::new([-1.0, -1.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([1.0, -1.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([0.0, 1.0, 4.5], [255, 0, 0, 255]),
    ];
    scene.add_mesh(Mesh::new(vertices, vec![0, 1, 2]).expect("valid triangle"));
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(31, 31), Some([255, 0, 0, 255]));
    assert_eq!(image.pixel(0, 0), Some([0, 0, 0, 255]));
}

#[test]
fn transparency_composites_over_background_and_stays_premultiplied() {
    let mut scene = Scene3D::new(8, 8, ortho_camera()).expect("scene");
    scene.background = [10, 20, 30, 255];
    scene.add_mesh(quad_mesh(0.0, [200, 100, 50, 64]));
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(4, 4), Some([58, 40, 35, 255]));

    let mut transparent = Scene3D::new(8, 8, ortho_camera()).expect("scene");
    transparent.background = [0, 0, 0, 0];
    transparent.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [255, 0, 0, 128], 1));
    let layer = transparent.render_cpu().expect("render");
    assert_eq!(layer.pixel(3, 3), Some([128, 0, 0, 128]));
}

#[test]
fn image_composite_over_uses_premultiplied_source_over() {
    let mut image = Image::new(1, 1, [100, 40, 20, 255]).expect("image");
    image.composite_over(&[64, 0, 0, 64]).expect("composite");
    assert_eq!(image.pixel(0, 0), Some([139, 30, 15, 255]));
    assert_eq!(image.composite_over(&[0, 0, 0]), Err(Error::Size));
}

#[test]
fn zero_sized_primitives_draw_nothing() {
    let mut scene = Scene3D::new(16, 16, ortho_camera()).expect("scene");
    scene.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [255, 0, 0, 255], 0));
    scene.add_lines(LineBatch::segment(
        Vertex3::new([-1.0, 0.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([1.0, 0.0, 0.0], [255, 0, 0, 255]),
        0,
    ));
    let image = scene.render_cpu().expect("render");
    assert!(
        image
            .rgba
            .as_chunks::<4>()
            .0
            .iter()
            .all(|pixel| *pixel == [0, 0, 0, 255])
    );
}

#[test]
fn invalid_topology_and_indices_report_errors() {
    let vertex = Vertex3::new([0.0, 0.0, 0.0], [255, 0, 0, 255]);
    assert_eq!(
        Mesh::new(vec![vertex], vec![0, 1]),
        Err(Error::Topology { len: 2, stride: 3 })
    );
    assert_eq!(
        Mesh::new(vec![vertex], vec![0, 0, 1]),
        Err(Error::IndexOutOfRange { batch: 0, index: 1 })
    );

    let mut scene = Scene3D::new(16, 16, ortho_camera()).expect("scene");
    scene
        .meshes
        .push(Mesh::new(vec![], vec![]).expect("empty mesh"));
    scene.meshes.push(Mesh {
        vertices: vec![vertex],
        indices: vec![0, 0, 5],
    });
    assert_eq!(
        scene.render_cpu(),
        Err(Error::IndexOutOfRange { batch: 1, index: 5 })
    );
}

#[test]
fn nonfinite_vertices_and_size_limits_are_rejected() {
    let mut scene = Scene3D::new(16, 16, ortho_camera()).expect("scene");
    scene.add_points(PointBatch::new(
        vec![Vertex3::new([f64::INFINITY, 0.0, 0.0], [255, 0, 0, 255])],
        1,
    ));
    assert_eq!(scene.render_cpu(), Err(Error::NonFinite));

    let mut tiny = Scene3D::new(16, 16, ortho_camera()).expect("scene");
    tiny.width = 0;
    assert_eq!(tiny.render_cpu(), Err(Error::Size));
    assert_eq!(Scene3D::new(0, 16, ortho_camera()), Err(Error::Size));
    assert_eq!(
        Scene3D::new(65535, 65535, ortho_camera()),
        Err(Error::TooLarge)
    );
    assert_eq!(Image::new(0, 1, [0, 0, 0, 255]), Err(Error::Size));
}

#[test]
fn render_cpu_into_reuses_valid_target_and_rejects_mismatch() {
    let mut scene = Scene3D::new(32, 32, ortho_camera()).expect("scene");
    scene.add_points(PointBatch::uniform(&[[0.0, 0.0, 0.0]], [0, 255, 0, 255], 2));
    let expected = scene.render_cpu().expect("render");
    let mut buffer = Image::new(32, 32, [9, 9, 9, 255]).expect("image");
    scene.render_cpu_into(&mut buffer).expect("render into");
    assert_eq!(buffer, expected);
    scene
        .render_cpu_into(&mut buffer)
        .expect("render into again");
    assert_eq!(buffer, expected);

    let mut wrong = Image::new(16, 16, [0, 0, 0, 255]).expect("image");
    assert_eq!(scene.render_cpu_into(&mut wrong), Err(Error::Size));
}
