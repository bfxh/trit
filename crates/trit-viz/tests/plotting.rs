use trit_ui::{Frame, Quad, Rect};
use trit_viz::{
    Axes3D, Camera, CameraRig, ColorMap, Error, Projection, RenderOptions, Scene3D, paint_colorbar,
    paint_legend,
};

fn ortho() -> Camera {
    Camera::orthographic(
        [0.0, 0.0, 8.0],
        [0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        4.0,
        0.1,
        20.0,
    )
    .expect("valid camera")
}

#[test]
fn colormap_samples_clamps_and_validates() {
    let viridis = ColorMap::viridis();
    assert_eq!(viridis.sample(-1.0), [68, 1, 84, 255]);
    assert_eq!(viridis.sample(0.5), [33, 145, 140, 255]);
    assert_eq!(viridis.sample(2.0), [253, 231, 37, 255]);
    assert_eq!(viridis.sample(f64::NAN), [68, 1, 84, 255]);

    let gray = ColorMap::grayscale();
    assert_eq!(gray.sample(0.5), [128, 128, 128, 255]);
    let warm = ColorMap::coolwarm();
    assert_eq!(warm.sample(0.5), [221, 221, 221, 255]);

    assert!(ColorMap::new(vec![(0.0, [0, 0, 0, 255])]).is_err());
    assert!(ColorMap::new(vec![(0.0, [0, 0, 0, 255]), (0.0, [255, 255, 255, 255])]).is_err());
    assert!(ColorMap::new(vec![(0.0, [0, 0, 0, 255]), (1.1, [255, 255, 255, 255])]).is_err());
}

#[test]
fn axes_lines_cover_axes_ticks_and_grid() {
    let axes = Axes3D::new([0.0, 0.0, 0.0], [4.0, 2.0, 6.0])
        .expect("axes")
        .with_ticks([2, 1, 3])
        .expect("ticks")
        .with_labels(["PX", "E", "Z"]);
    assert_eq!(axes.min(), [0.0, 0.0, 0.0]);
    assert_eq!(axes.max(), [4.0, 2.0, 6.0]);
    assert_eq!(axes.ticks(), [2, 1, 3]);
    assert_eq!(axes.labels(), ["PX", "E", "Z"]);
    assert_eq!(axes.tick_values(0).expect("ticks"), [0.0, 2.0, 4.0]);
    assert_eq!(axes.tick_values(1).expect("ticks"), [0.0, 2.0]);
    assert!(axes.tick_values(3).is_err());

    let lines = axes.lines().expect("lines");
    assert_eq!(lines.width, 1);
    assert_eq!(lines.vertices.len(), 54);
    assert_eq!(lines.indices.len(), 54);
    assert_eq!(lines.vertices[0].color, [255, 84, 84, 255]);
    assert_eq!(lines.vertices[2].color, [84, 230, 120, 255]);
    assert_eq!(lines.vertices[4].color, [88, 156, 255, 255]);
    assert!(
        lines
            .vertices
            .iter()
            .any(|vertex| vertex.color == [62, 72, 88, 255])
    );

    assert!(Axes3D::new([1.0, 0.0, 0.0], [1.0, 1.0, 1.0]).is_err());
    assert!(
        Axes3D::new([0.0, 0.0, 0.0], [1.0, 1.0, 1.0])
            .expect("axes")
            .with_ticks([0, 4, 4])
            .is_err()
    );
    assert!(Axes3D::new([f64::NAN, 0.0, 0.0], [1.0, 1.0, 1.0]).is_err());
}

#[test]
fn axes_overlay_places_tick_labels_and_titles() {
    let axes = Axes3D::new([-1.0, -1.0, -1.0], [1.0, 1.0, 1.0])
        .expect("axes")
        .with_ticks([2, 2, 2])
        .expect("ticks");
    let frame = axes.overlay(&ortho(), 160, 120).expect("overlay");
    assert_eq!((frame.width, frame.height), (160, 120));
    let glyphs = frame
        .quads
        .iter()
        .filter(|quad| quad.kind == trit_ui::Kind::Glyph)
        .count();
    assert_eq!(glyphs, 15);
    assert!(frame.quads.iter().all(|quad| quad.color[3] > 0));
    assert!(axes.overlay(&ortho(), 0, 120).is_err());
}

#[test]
fn camera_rig_orbits_zooms_and_pans() {
    let projection = Projection::Orthographic {
        half_height: 2.0,
        near: 0.1,
        far: 20.0,
    };
    let mut rig = CameraRig::new([0.0, 0.0, 0.0], 5.0, 0.0, 0.0, projection).expect("rig");
    let start = rig.camera().expect("camera");
    assert!((start.eye().x).abs() < 1e-12);
    assert!((start.eye().z - 5.0).abs() < 1e-12);
    assert!(matches!(
        start.projection(),
        Projection::Orthographic {
            half_height: 2.0,
            ..
        }
    ));

    rig.orbit(90.0, 0.0).expect("orbit");
    let orbited = rig.camera().expect("camera");
    assert!((orbited.eye().x - 5.0).abs() < 1e-9);
    assert!(orbited.eye().z.abs() < 1e-9);
    assert_eq!(rig.yaw_deg(), 90.0);
    assert_eq!(rig.pitch_deg(), 0.0);

    rig.zoom(0.5).expect("zoom");
    assert_eq!(rig.distance(), 5.0);
    assert!(matches!(
        rig.camera().expect("camera").projection(),
        Projection::Orthographic {
            half_height: 1.0,
            ..
        }
    ));

    rig.pan(1.0, 2.0).expect("pan");
    let target = rig.target();
    assert!((target.x).abs() < 1e-9);
    assert!((target.y - 2.0).abs() < 1e-9);
    assert!((target.z + 1.0).abs() < 1e-9);
    assert!(rig.orbit(0.0, 100.0).is_err());
    assert_eq!(rig.pitch_deg(), 0.0);
    assert!(rig.zoom(0.0).is_err());

    assert!(CameraRig::new([0.0, 0.0, 0.0], 0.0, 0.0, 0.0, projection).is_err());
    assert!(CameraRig::new([0.0, 0.0, 0.0], 5.0, 0.0, 90.0, projection).is_err());
    let mut perspective = CameraRig::new(
        [0.0, 0.0, 0.0],
        5.0,
        0.0,
        0.0,
        Projection::Perspective {
            fov_y_deg: 60.0,
            near: 0.1,
            far: 20.0,
        },
    )
    .expect("rig");
    perspective.zoom(2.0).expect("zoom");
    assert_eq!(perspective.distance(), 10.0);
}

#[test]
fn colorbar_and_legend_paint_into_frame() {
    let map = ColorMap::grayscale();
    let mut frame = Frame::new(80, 80);
    paint_colorbar(&mut frame, 4, 4, 8, 40, &map, 0.0, 10.0).expect("colorbar");
    assert_eq!(frame.quads.len(), 44);
    let bar = trit_ui::rasterize(&frame).expect("rasterize");
    let top = &bar[4 * (5 * 80 + 5)..4 * (5 * 80 + 5) + 4];
    let bottom = &bar[4 * (42 * 80 + 5)..4 * (42 * 80 + 5) + 4];
    assert!(top[0] > 240);
    assert!(bottom[0] < 15);
    assert_eq!(top[3], 255);

    let before = frame.quads.len();
    paint_legend(
        &mut frame,
        4,
        50,
        &[([255, 0, 0, 255], "A"), ([0, 255, 0, 255], "B")],
    );
    assert_eq!(frame.quads.len(), before + 5);
    let legend = trit_ui::rasterize(&frame).expect("rasterize legend");
    let swatch = &legend[4 * (54 * 80 + 8)..4 * (54 * 80 + 8) + 4];
    assert_eq!(swatch, [255, 0, 0, 255]);

    assert!(paint_colorbar(&mut frame, 0, 0, 8, 8, &map, 1.0, 1.0).is_err());
    assert!(paint_colorbar(&mut frame, 0, 0, 0, 8, &map, 0.0, 1.0).is_err());
}

#[test]
fn render_options_composite_frame_over_scene() {
    let scene = Scene3D::new(32, 32, ortho()).expect("scene");
    let mut frame = Frame::new(32, 32);
    frame.quads.push(Quad::solid(
        Rect::new(0, 0, 8, 8),
        frame.viewport(),
        [200, 40, 40, 255],
        0,
    ));
    let image = RenderOptions::new()
        .render_with_frame(&scene, &frame)
        .expect("render");
    assert_eq!(image.pixel(2, 2), Some([200, 40, 40, 255]));
    assert_eq!(image.pixel(20, 20), Some([0, 0, 0, 255]));

    let wrong = Frame::new(16, 16);
    assert_eq!(
        RenderOptions::new().render_with_frame(&scene, &wrong),
        Err(Error::Size)
    );
    let mut image = image;
    assert_eq!(
        trit_viz::composite_frame(&mut image, &wrong),
        Err(Error::Size)
    );
}
