use trit_viz::{
    Camera, ColorMap, ColorMapPreset, Font, Plot3D, Scene3D, TextStyle, Volume,
    VolumeRenderOptions, VolumeSlice,
};
fn fixture_font() -> Font {
    let path =
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf");
    Font::load(path).expect("test font fixture must load")
}
fn gradient_volume() -> Volume {
    let mut values = Vec::with_capacity(8);
    for z in 0..2 {
        for y in 0..2 {
            for x in 0..2 {
                values.push((x + 2 * (y + 2 * z)) as f64 * 2.0);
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
fn slice_at_matches_grid_slice_and_interpolates() {
    let volume = gradient_volume();
    let map = ColorMap::viridis();
    let explicit = volume.slice(0, 1, &map).expect("grid slice");
    let aligned = volume.slice_at(0, 1.0, &map).expect("aligned slice");
    assert_eq!(aligned.vertices.len(), explicit.vertices.len());
    assert_eq!(aligned.indices, explicit.indices);
    for (actual, expected) in aligned.vertices.iter().zip(&explicit.vertices) {
        assert!((actual.position[0] - expected.position[0]).abs() < 1e-12);
        assert!((actual.position[1] - expected.position[1]).abs() < 1e-12);
        assert!((actual.position[2] - expected.position[2]).abs() < 1e-12);
        assert_eq!(actual.color, expected.color);
    }

    let interpolated = volume.slice_at(0, 0.25, &map).expect("interpolated");
    assert_eq!(interpolated.vertices.len(), 4);
    let values = [0.5_f64, 4.5, 8.5, 12.5];
    let positions = [
        [0.25, 0.0, 0.0],
        [0.25, 1.0, 0.0],
        [0.25, 0.0, 1.0],
        [0.25, 1.0, 1.0],
    ];
    for (index, (vertex, expected)) in interpolated
        .vertices
        .iter()
        .zip(values.iter().zip(positions))
        .enumerate()
    {
        assert_eq!(vertex.position, expected.1, "vertex {index}");
        let normalized = (expected.0 - 0.0) / (14.0 - 0.0);
        assert_eq!(vertex.color, map.sample(normalized), "vertex {index}");
    }

    let y_mid = volume.slice_at(1, 0.5, &map).expect("y slice");
    assert_eq!(y_mid.vertices.len(), 4);
    assert_eq!(y_mid.vertices[0].position, [0.0, 0.5, 0.0]);
    assert_eq!(y_mid.vertices[0].color, map.sample(2.0 / 14.0));
    assert_eq!(y_mid.vertices[3].position, [1.0, 0.5, 1.0]);
    assert_eq!(y_mid.vertices[3].color, map.sample(12.0 / 14.0));

    let ranged = volume
        .slice_at_range(2, 1.0, &map, Some((0.0, 20.0)))
        .expect("ranged slice");
    assert_eq!(ranged.vertices[0].color, map.sample(8.0 / 20.0));
    assert_eq!(ranged.vertices[3].color, map.sample(14.0 / 20.0));
}

#[test]
fn volume_world_bounds_and_slice_validation() {
    let volume =
        Volume::new([2, 2, 2], vec![1.0; 8], [-1.0, 2.0, 3.0], [2.0, 4.0, 6.0]).expect("volume");
    assert_eq!(
        volume.world_bounds().expect("bounds"),
        ([-1.0, 2.0, 3.0], [1.0, 6.0, 9.0])
    );
    assert!(VolumeSlice::new(3, 0.0).is_err());
    assert!(VolumeSlice::new(0, f64::NAN).is_err());
    assert_eq!(
        VolumeSlice::new(2, 1.5).expect("slice"),
        VolumeSlice {
            axis: 2,
            position: 1.5
        }
    );

    let map = ColorMap::viridis();
    assert!(volume.slice_at(3, 0.0, &map).is_err());
    assert!(volume.slice_at(0, -1.01, &map).is_err());
    assert!(volume.slice_at(0, 1.01, &map).is_err());
    assert!(volume.slice_at(0, f64::INFINITY, &map).is_err());
    assert!(
        volume
            .slice_at_range(0, 0.0, &map, Some((1.0, 1.0)))
            .is_err()
    );
    assert!(
        volume
            .slice_at_range(0, 0.0, &map, Some((f64::NAN, 1.0)))
            .is_err()
    );

    let flat = Volume::new([2, 2, 2], vec![3.0; 8], [0.0; 3], [1.0; 3]).expect("flat");
    let mesh = flat.slice_at(1, 0.5, &map).expect("flat slice");
    assert_eq!(mesh.vertices[0].color, map.sample(0.5));
}

#[test]
fn plot3d_slices_validate_and_store_specs() {
    let scene = Scene3D::new(160, 120, camera()).expect("scene");
    let no_volume = Plot3D::new(scene).expect("plot");
    assert!(no_volume.with_slice(0, 0.5).is_err());

    let scene = Scene3D::new(160, 120, camera()).expect("scene");
    let plot = Plot3D::new(scene)
        .expect("plot")
        .with_volume(gradient_volume(), VolumeRenderOptions::default());
    assert!(plot.clone().with_slice(3, 0.5).is_err());
    assert!(plot.clone().with_slice(0, -0.1).is_err());
    assert!(plot.clone().with_slice(0, 1.1).is_err());
    assert!(plot.clone().with_slice(0, f64::NAN).is_err());

    let sliced = plot.with_slice(0, 0.5).expect("slice");
    assert_eq!(sliced.scene.meshes.len(), 1);
    assert_eq!(sliced.scene.meshes[0].vertices[0].position, [0.5, 0.0, 0.0]);
    assert!(sliced.colorbar);

    let ortho = sliced
        .with_orthoslices([0.25, 0.5, 0.75])
        .expect("orthoslices");
    assert_eq!(ortho.scene.meshes.len(), 4);
    assert_eq!(ortho.scene.meshes[1].vertices[0].position, [0.25, 0.0, 0.0]);
    assert_eq!(ortho.scene.meshes[2].vertices[0].position, [0.0, 0.5, 0.0]);
    assert_eq!(ortho.scene.meshes[3].vertices[0].position, [0.0, 0.0, 0.75]);
    assert!(ortho.with_orthoslices([0.5, 2.0, 0.5]).is_err());
}

#[test]
fn plot3d_volume_rendering_toggle_and_slice_render() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let background = [12, 14, 18, 255];
    let base = blank_plot(cube_volume(), 240, 180).with_background(background);
    let blank = base
        .clone()
        .with_volume_rendering(false)
        .render(&font, &style)
        .expect("blank render");
    assert_eq!(non_background_pixels(&blank, background), 0);

    let dvr = base.clone().render(&font, &style).expect("dvr render");
    assert!(non_background_pixels(&dvr, background) > 0);

    let sliced = base
        .clone()
        .with_color_map(ColorMapPreset::Turbo.into())
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_volume_rendering(false)
        .with_slice(0, 1.5)
        .expect("slice")
        .with_slice(1, 1.5)
        .expect("slice")
        .render(&font, &style)
        .expect("slice render");
    assert!(non_background_pixels(&sliced, background) > 0);
    assert_ne!(sliced.rgba, blank.rgba);
    assert_ne!(sliced.rgba, dvr.rgba);
}

#[test]
fn plot3d_orthoslices_colorbar_and_final_color_map_render() {
    let font = fixture_font();
    let style = TextStyle::new(12, [232, 238, 248, 255]);
    let base = blank_plot(cube_volume(), 320, 240).with_volume_rendering(false);
    let viridis_plot = base
        .clone()
        .with_color_map(ColorMap::viridis())
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_orthoslices([1.5, 1.5, 1.5])
        .expect("orthoslices");
    let turbo_plot = base
        .clone()
        .with_color_map(ColorMapPreset::Turbo.into())
        .with_color_range(0.0, 1.0)
        .expect("range")
        .with_orthoslices([1.5, 1.5, 1.5])
        .expect("orthoslices");
    let auto_plot = base
        .clone()
        .with_color_map(ColorMap::viridis())
        .with_orthoslices([1.5, 1.5, 1.5])
        .expect("orthoslices");
    let wide_plot = base
        .with_color_map(ColorMap::viridis())
        .with_color_range(0.0, 2.0)
        .expect("range")
        .with_orthoslices([1.5, 1.5, 1.5])
        .expect("orthoslices");
    assert_ne!(
        wide_plot.scene.meshes[0].vertices[0].color,
        auto_plot.scene.meshes[0].vertices[0].color
    );
    let viridis = viridis_plot.render(&font, &style).expect("viridis render");
    let turbo = turbo_plot.render(&font, &style).expect("turbo render");
    let auto_range = auto_plot.render(&font, &style).expect("auto range render");
    let wide_range = wide_plot.render(&font, &style).expect("wide range render");
    assert_eq!((viridis.width, viridis.height), (320, 240));
    assert_num_diff(&viridis.rgba, &turbo.rgba);
    assert_num_diff(&auto_range.rgba, &wide_range.rgba);
}

fn assert_num_diff(left: &[u8], right: &[u8]) {
    assert_eq!(left.len(), right.len());
    let differing = left.iter().zip(right).filter(|(a, b)| a != b).count();
    assert!(differing > 0, "expected differing pixels, got {differing}");
}
