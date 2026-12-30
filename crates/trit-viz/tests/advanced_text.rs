use std::path::Path;

use trit_viz::{
    Axes3D, CameraRig, ColorMapPreset, FeatureGate, Font, Image, Projection, Scene3D, TextAlign,
    TextStyle, axes_labels, draw_axes_labels, draw_colorbar, draw_legend, draw_text, measure_text,
    wrap_text,
};

fn font() -> Font {
    Font::load(Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf"))
        .expect("latin fixture")
}

fn cjk_font() -> Font {
    Font::load(Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_cjk.ttf"))
        .expect("cjk fixture")
}

fn non_background_pixels(image: &Image) -> usize {
    image
        .rgba
        .as_chunks::<4>()
        .0
        .iter()
        .filter(|pixel| pixel[..3] != [10, 14, 22])
        .count()
}
#[test]
fn truetype_font_parses_ascii_greek_accents_and_advances() {
    let font = font();
    assert!(font.units_per_em() > 0);
    assert!(font.line_height(16) > 0);
    assert!(font.ascent(16) > 0);
    assert!(font.has_glyph('A'));
    assert!(font.has_glyph('é'));
    assert!(font.has_glyph('μ'));
    assert!(font.has_glyph('°'));
    assert!(!font.has_glyph('中'));
    assert!(font.glyph_id('A').is_some());
    assert!(font.advance('A', 16) > 0);
    assert_eq!(font.advance('中', 16), 0);

    let bitmap = font.glyph_bitmap('A', 24).expect("A bitmap");
    assert!(bitmap.width > 4 && bitmap.height > 8);
    assert!(bitmap.x_offset >= 0);
    assert!(bitmap.y_offset < 0);
    assert_eq!(
        bitmap.coverage.len(),
        usize::from(bitmap.width) * usize::from(bitmap.height)
    );
    assert!(bitmap.coverage.iter().any(|&coverage| coverage > 128));
    assert!(font.glyph_bitmap(' ', 24).is_none());
    assert!(font.glyph_bitmap('中', 24).is_none());
    let cached = font.glyph_bitmap('A', 24).expect("cached bitmap");
    assert_eq!(bitmap, cached);
}
#[test]
fn cjk_font_renders_utf8_glyphs() {
    let font = cjk_font();
    assert!(font.has_glyph('中'));
    assert!(font.has_glyph('文'));
    let bitmap = font.glyph_bitmap('中', 28).expect("CJK bitmap");
    assert!(bitmap.coverage.iter().filter(|&&value| value > 32).count() > 30);

    let mut image = Image::new(260, 80, [10, 14, 22, 255]).expect("image");
    let style = TextStyle::new(28, [240, 240, 240, 255]);
    let metrics = draw_text(&mut image, &font, 8, 8, &style, "中文测试");
    assert!(metrics.width > 80);
    assert!(metrics.height >= 28);
    assert!(non_background_pixels(&image) > 150);
}
#[test]
fn draw_text_honors_alignment_and_wrapping() {
    let font = font();
    let style = TextStyle::new(18, [255, 255, 255, 255]);
    let centered = style.with_align(TextAlign::Center);
    let right = style.with_align(TextAlign::Right);
    let metrics = measure_text(&font, "Trit", &style);
    assert_eq!(measure_text(&font, "Trit", &centered), metrics);

    let mut left_img = Image::new(180, 60, [0, 0, 0, 255]).expect("image");
    let mut right_img = Image::new(180, 60, [0, 0, 0, 255]).expect("image");
    draw_text(&mut left_img, &font, 20, 10, &style, "Trit");
    draw_text(&mut right_img, &font, 160, 10, &right, "Trit");
    assert_ne!(left_img.rgba, right_img.rgba);
    let shift = 160 - i32::from(metrics.width);
    let mut expected = Image::new(180, 60, [0, 0, 0, 255]).expect("image");
    draw_text(&mut expected, &font, shift, 10, &style, "Trit");
    assert_eq!(right_img.rgba, expected.rgba);

    let lines = wrap_text(&font, "alpha beta gamma delta epsilon", 14, 70);
    assert!(lines.len() > 1, "expected wrapped lines, got {lines:?}");
    for line in &lines {
        assert!(
            measure_text(&font, line, &TextStyle::new(14, [255; 4])).width <= 70,
            "line too wide: {line:?}"
        );
    }
    assert_eq!(lines.join(" "), "alpha beta gamma delta epsilon");
    assert_eq!(wrap_text(&font, "a\nb", 14, 0), vec!["a", "b"]);
}
#[test]
fn axes_labels_stay_in_viewport_and_do_not_overlap() {
    let font = font();
    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        7.0,
        35.0,
        25.0,
        Projection::Perspective {
            fov_y_deg: 40.0,
            near: 0.1,
            far: 50.0,
        },
    )
    .expect("rig")
    .camera()
    .expect("camera");
    let axes = Axes3D::new([-1.0, -1.0, -1.0], [1.0, 1.0, 1.0])
        .expect("axes")
        .with_ticks([3, 3, 3])
        .expect("ticks")
        .with_labels(["X", "Y", "Z"]);
    let style = TextStyle::new(13, [230, 236, 245, 255]);
    let labels = axes_labels(&axes, &camera, 640, 480, &font, &style).expect("labels");
    assert!(!labels.is_empty());
    assert!(labels.iter().any(|label| label.text == "X"));
    assert!(labels.iter().any(|label| label.text == "Y"));
    assert!(labels.iter().any(|label| label.text == "Z"));
    let mut boxes: Vec<(i32, i32, i32, i32)> = Vec::new();
    for label in &labels {
        let size = measure_text(&font, &label.text, &style);
        let left = label.x;
        let top = label.y;
        let right = left + i32::from(size.width);
        let bottom = top + i32::from(size.height);
        assert!(left >= 0 && top >= 0 && right <= 640 && bottom <= 480);
        let current = (left, top, right, bottom);
        for other in &boxes {
            let overlap = left < other.2 && other.0 < right && top < other.3 && other.1 < bottom;
            assert!(!overlap, "label overlap: {label:?} with {other:?}");
        }
        boxes.push(current);
    }

    let mut image = Image::new(640, 480, [10, 14, 22, 255]).expect("image");
    let drawn =
        draw_axes_labels(&mut image, &axes, &camera, 640, 480, &font, &style).expect("draw");
    assert_eq!(drawn, labels.len());
    assert!(non_background_pixels(&image) > 100);
    assert!(
        axes_labels(&axes, &camera, 0, 480, &font, &style).is_err(),
        "zero width must fail"
    );
}
#[test]
fn colorbar_and_legend_draw_with_true_type_labels() {
    let font = font();
    let map = ColorMapPreset::Turbo.build();
    let mut image = Image::new(320, 200, [10, 14, 22, 255]).expect("image");
    let style = TextStyle::new(12, [238, 242, 250, 255]);
    draw_colorbar(&mut image, 20, 20, 12, 150, &map, -1.0, 2.0, &font, &style).expect("colorbar");
    draw_legend(
        &mut image,
        160,
        40,
        &[(map.sample(0.2), "low"), (map.sample(0.8), "high")],
        &font,
        &style.with_align(TextAlign::Center),
    )
    .expect("legend");
    assert!(non_background_pixels(&image) > 1500);
    assert!(draw_colorbar(&mut image, 0, 0, 12, 100, &map, 1.0, 1.0, &font, &style).is_err());
    assert!(draw_legend(&mut image, 0, 0, &[], &font, &style).is_ok());
}
#[test]
fn feature_gate_renders_scene_with_labels() {
    let font = font();
    let camera = CameraRig::new(
        [0.0, 0.0, 0.0],
        6.0,
        35.0,
        25.0,
        Projection::Perspective {
            fov_y_deg: 40.0,
            near: 0.1,
            far: 40.0,
        },
    )
    .expect("rig")
    .camera()
    .expect("camera");
    let mut scene = Scene3D::new(320, 220, camera).expect("scene");
    scene.background = [10, 14, 22, 255];
    let axes = Axes3D::new([-1.0, -1.0, -1.0], [1.0, 1.0, 1.0])
        .expect("axes")
        .with_labels(["X", "Y", "Z"]);
    scene.add_lines(axes.lines().expect("axis lines"));
    let gate = FeatureGate::new(&scene).expect("gate");
    let plain = gate.render(&scene).expect("plain render");
    let labeled = gate
        .render_with_labels(
            &scene,
            &axes,
            &font,
            &TextStyle::new(12, [235, 240, 250, 255]),
        )
        .expect("labeled render");
    assert_eq!(labeled.width, 320);
    assert_eq!(labeled.height, 220);
    assert_ne!(plain.rgba, labeled.rgba);
}
