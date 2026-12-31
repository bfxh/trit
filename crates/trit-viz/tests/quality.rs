use trit_viz::{Antialias, Camera, Error, Image, Mesh, RenderOptions, Scene3D, Vertex3};

fn ortho() -> Camera {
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

fn quad(z: f64, color: [u8; 4]) -> Mesh {
    let vertices = vec![
        Vertex3::new([-2.0, -2.0, z], color),
        Vertex3::new([2.0, -2.0, z], color),
        Vertex3::new([2.0, 2.0, z], color),
        Vertex3::new([-2.0, 2.0, z], color),
    ];
    Mesh::new(vertices, vec![0, 1, 2, 0, 2, 3]).expect("valid quad")
}

#[test]
fn transparent_fragments_composite_far_to_near_independent_of_draw_order() {
    let far = quad(0.0, [0, 0, 255, 128]);
    let near = quad(2.0, [255, 0, 0, 128]);

    let mut far_first = Scene3D::new(8, 8, ortho()).expect("scene");
    far_first.add_mesh(far.clone());
    far_first.add_mesh(near.clone());
    let image_a = far_first.render_cpu().expect("render");
    assert_eq!(image_a.pixel(4, 4), Some([128, 0, 64, 255]));

    let mut near_first = Scene3D::new(8, 8, ortho()).expect("scene");
    near_first.add_mesh(near);
    near_first.add_mesh(far);
    let image_b = near_first.render_cpu().expect("render");
    assert_eq!(image_b, image_a);
}

#[test]
fn opaque_surface_occludes_transparent_fragments_behind_it() {
    let opaque = quad(2.0, [255, 0, 0, 255]);
    let behind = quad(0.0, [0, 0, 255, 128]);

    let mut scene = Scene3D::new(8, 8, ortho()).expect("scene");
    scene.add_mesh(behind);
    scene.add_mesh(opaque.clone());
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(4, 4), Some([255, 0, 0, 255]));

    let front = quad(3.0, [0, 0, 255, 128]);
    let mut scene = Scene3D::new(8, 8, ortho()).expect("scene");
    scene.add_mesh(opaque);
    scene.add_mesh(front);
    let image = scene.render_cpu().expect("render");
    assert_eq!(image.pixel(4, 4), Some([127, 0, 128, 255]));
}

#[test]
fn supersample2_blends_edge_pixels_without_changing_default_output() {
    let vertices = vec![
        Vertex3::new([-1.0, -1.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([0.125, -1.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([0.125, 1.0, 0.0], [255, 0, 0, 255]),
        Vertex3::new([-1.0, 1.0, 0.0], [255, 0, 0, 255]),
    ];
    let mut scene = Scene3D::new(8, 8, ortho()).expect("scene");
    scene.add_mesh(Mesh::new(vertices, vec![0, 1, 2, 0, 2, 3]).expect("mesh"));

    let plain = RenderOptions::new()
        .with_antialias(Antialias::None)
        .render(&scene)
        .expect("render");
    assert!(
        plain
            .rgba
            .as_chunks::<4>()
            .0
            .iter()
            .all(|pixel| pixel[0] == 0 || pixel[0] == 255)
    );

    let smooth = RenderOptions::new()
        .with_antialias(Antialias::Supersample2)
        .render(&scene)
        .expect("render");
    assert_eq!(smooth.pixel(4, 4), Some([128, 0, 0, 255]));
    assert_eq!(smooth.pixel(0, 4), Some([255, 0, 0, 255]));
    assert_eq!(smooth.pixel(7, 4), Some([0, 0, 0, 255]));
    assert_eq!(smooth.pixel(4, 4), Some([128, 0, 0, 255]));
}

#[test]
fn backface_culling_rejects_clockwise_triangles() {
    let front = Mesh::new(
        vec![
            Vertex3::new([-2.0, -2.0, 0.0], [255, 0, 0, 255]),
            Vertex3::new([2.0, -2.0, 0.0], [255, 0, 0, 255]),
            Vertex3::new([0.0, 2.0, 0.0], [255, 0, 0, 255]),
        ],
        vec![0, 1, 2],
    )
    .expect("front");
    let back = Mesh::new(
        vec![
            Vertex3::new([-2.0, -2.0, 0.0], [0, 0, 255, 255]),
            Vertex3::new([0.0, 2.0, 0.0], [0, 0, 255, 255]),
            Vertex3::new([2.0, -2.0, 0.0], [0, 0, 255, 255]),
        ],
        vec![0, 1, 2],
    )
    .expect("back");

    let mut back_scene = Scene3D::new(16, 16, ortho()).expect("scene");
    back_scene.add_mesh(back);
    let unculled = RenderOptions::new().render(&back_scene).expect("render");
    assert_eq!(unculled.pixel(8, 8), Some([0, 0, 255, 255]));
    let culled = RenderOptions::new()
        .with_backface_culling(true)
        .render(&back_scene)
        .expect("render");
    assert_eq!(culled.pixel(8, 8), Some([0, 0, 0, 255]));

    let mut front_scene = Scene3D::new(16, 16, ortho()).expect("scene");
    front_scene.add_mesh(front);
    let culled = RenderOptions::new()
        .with_backface_culling(true)
        .render(&front_scene)
        .expect("render");
    assert_eq!(culled.pixel(8, 8), Some([255, 0, 0, 255]));
}

#[test]
fn render_options_validate_target_and_supersample_limits() {
    let scene = Scene3D::new(8, 8, ortho()).expect("scene");
    let mut wrong = Image::new(4, 4, [0, 0, 0, 255]).expect("image");
    assert_eq!(
        RenderOptions::new().render_into(&scene, &mut wrong),
        Err(Error::Size)
    );

    let wide = Scene3D::new(40000, 2, ortho()).expect("scene");
    assert_eq!(
        RenderOptions::new()
            .with_antialias(Antialias::Supersample2)
            .render(&wide),
        Err(Error::TooLarge)
    );
}
