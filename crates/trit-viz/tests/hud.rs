use trit_ui::{Node, Palette, Style, Ui};
use trit_viz::{Camera, Error, Scene3D};

fn camera() -> Camera {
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

fn ui_with_box(width: u16, height: u16, background: [u8; 4]) -> Ui {
    let mut ui = Ui::new(
        width,
        height,
        Node::panel("root").style(Style::new().padding(2)),
    );
    ui.add(
        ui.root(),
        Node::panel("box").style(
            Style::new()
                .width(30)
                .height(30)
                .palette(Palette::default().background(background)),
        ),
    );
    ui
}

#[test]
fn hud_is_composited_over_rendered_scene() {
    let mut scene = Scene3D::new(64, 64, camera()).expect("scene");
    scene.background = [10, 20, 30, 255];
    let mut ui = ui_with_box(64, 64, [200, 40, 40, 255]);
    let image = scene.render_cpu_with_hud(&mut ui).expect("render");
    assert_eq!(image.pixel(10, 10), Some([200, 40, 40, 255]));
    assert_eq!(image.pixel(50, 50), Some([10, 20, 30, 255]));
}

#[test]
fn translucent_hud_stays_premultiplied_over_transparent_scene() {
    let mut scene = Scene3D::new(64, 64, camera()).expect("scene");
    scene.background = [0, 0, 0, 0];
    let mut ui = ui_with_box(64, 64, [200, 100, 50, 128]);
    let image = scene.render_cpu_with_hud(&mut ui).expect("render");
    assert_eq!(image.pixel(10, 10), Some([100, 50, 25, 128]));
    assert_eq!(image.pixel(50, 50), Some([0, 0, 0, 0]));
}

#[test]
fn hud_viewport_must_match_scene_size() {
    let mut scene = Scene3D::new(64, 64, camera()).expect("scene");
    let mut ui = Ui::new(32, 32, Node::panel("root"));
    assert_eq!(scene.render_cpu_with_hud(&mut ui), Err(Error::Size));
}
