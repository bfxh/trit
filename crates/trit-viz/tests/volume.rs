use trit_viz::{ColorMap, Volume};

fn grid_volume() -> Volume {
    let values = (0..27).map(|value| value as f64).collect();
    Volume::new([3, 3, 3], values, [0.0, 0.0, 0.0], [1.0, 2.0, 3.0]).expect("volume")
}

#[test]
fn volume_validates_shape_values_and_spacing() {
    let _ = grid_volume();
    assert!(Volume::new([1, 3, 3], vec![0.0; 9], [0.0; 3], [1.0; 3]).is_err());
    assert!(Volume::new([2, 2, 2], vec![0.0; 7], [0.0; 3], [1.0; 3]).is_err());
    assert!(Volume::new([2, 2, 2], vec![0.0; 8], [0.0; 3], [1.0, 0.0, 1.0]).is_err());
    assert!(Volume::new([2, 2, 2], vec![f64::NAN; 8], [0.0; 3], [1.0; 3]).is_err());
    assert!(Volume::new([2, 2, 2], vec![0.0; 8], [f64::INFINITY, 0.0, 0.0], [1.0; 3]).is_err());
}

#[test]
fn slice_extracts_axis_plane_with_scalar_colors() {
    let volume = grid_volume();
    let map = ColorMap::grayscale();
    let mesh = volume.slice(2, 1, &map).expect("slice");
    assert_eq!(mesh.vertices.len(), 9);
    assert_eq!(mesh.indices.len(), 24);
    assert!(mesh.vertices.iter().all(|vertex| vertex.position[2] == 3.0));
    assert_eq!(mesh.vertices[0].position, [0.0, 0.0, 3.0]);
    assert_eq!(mesh.vertices[0].color, map.sample(9.0 / 26.0));
    assert_eq!(mesh.vertices[8].position, [2.0, 4.0, 3.0]);
    assert_eq!(mesh.vertices[8].color, map.sample(17.0 / 26.0));
    assert!(volume.slice(0, 3, &map).is_err());
    assert!(volume.slice(3, 0, &map).is_err());
}

#[test]
fn isosurface_extracts_sphere_with_finite_vertices_and_colors() {
    let dims = [9, 9, 9];
    let mut values = Vec::with_capacity(9 * 9 * 9);
    for z in 0..9 {
        for y in 0..9 {
            for x in 0..9 {
                let px = -1.2 + 0.3 * x as f64;
                let py = -1.2 + 0.3 * y as f64;
                let pz = -1.2 + 0.3 * z as f64;
                values.push((px * px + py * py + pz * pz).sqrt() - 0.75);
            }
        }
    }
    let volume = Volume::new(dims, values, [-1.2, -1.2, -1.2], [0.3, 0.3, 0.3]).expect("volume");
    let map = ColorMap::viridis();
    let mesh = volume.isosurface(0.0, &map).expect("isosurface");
    assert!(!mesh.vertices.is_empty());
    assert!(!mesh.indices.is_empty());
    assert_eq!(mesh.indices.len() % 3, 0);
    let expected_color = map.sample(0.75 / (3.0_f64.sqrt() * 1.2));
    for vertex in &mesh.vertices {
        assert!(vertex.position.iter().all(|value| value.is_finite()));
        let radius =
            (vertex.position[0].powi(2) + vertex.position[1].powi(2) + vertex.position[2].powi(2))
                .sqrt();
        assert!((radius - 0.75).abs() < 0.16, "radius {radius}");
        assert_eq!(vertex.color, expected_color);
    }
    let empty = volume.isosurface(100.0, &map).expect("empty");
    assert!(empty.vertices.is_empty());
    assert!(empty.indices.is_empty());
    assert!(volume.isosurface(f64::NAN, &map).is_err());
}
