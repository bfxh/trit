use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use trit_viz::{
    Mesh, Vertex3, encode_obj, encode_ply_binary, encode_stl_ascii, encode_stl_binary, parse_obj,
    parse_ply_binary, parse_stl, read_obj, read_ply_binary, read_stl, write_obj, write_ply_binary,
    write_stl, write_stl_ascii,
};

fn temp_path(name: &str) -> PathBuf {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("clock")
        .as_nanos();
    std::env::temp_dir().join(format!("trit-viz-{name}-{}-{nanos}", std::process::id()))
}

fn sample_mesh() -> Mesh {
    Mesh::new(
        vec![
            Vertex3::new([0.0, 0.0, 0.0], [255, 0, 0, 255]),
            Vertex3::new([1.0, 0.0, 0.0], [0, 255, 0, 255]),
            Vertex3::new([0.0, 1.0, 0.0], [0, 0, 255, 255]),
            Vertex3::new([0.0, 0.0, 1.0], [1, 2, 3, 255]),
        ],
        vec![0, 1, 2, 0, 2, 3],
    )
    .expect("mesh")
}

fn assert_positions_close(actual: &Mesh, expected: &Mesh) {
    assert_eq!(actual.indices, expected.indices);
    assert_eq!(actual.vertices.len(), expected.vertices.len());
    for (a, b) in actual.vertices.iter().zip(&expected.vertices) {
        for axis in 0..3 {
            assert!(
                (a.position[axis] - b.position[axis]).abs() < 1e-6,
                "axis {axis}: {} vs {}",
                a.position[axis],
                b.position[axis]
            );
        }
    }
}

#[test]
fn stl_binary_round_trip_and_normals() {
    let mesh = sample_mesh();
    let bytes = encode_stl_binary(&mesh).expect("encode binary STL");
    assert_eq!(bytes.len(), 84 + 50 * 2);
    assert_eq!(&bytes[80..84], &2_u32.to_le_bytes());
    let first_normal = [
        f32::from_le_bytes(bytes[84..88].try_into().unwrap()),
        f32::from_le_bytes(bytes[88..92].try_into().unwrap()),
        f32::from_le_bytes(bytes[92..96].try_into().unwrap()),
    ];
    assert!((first_normal[0]).abs() < 1e-6);
    assert!((first_normal[1]).abs() < 1e-6);
    assert!((first_normal[2] - 1.0).abs() < 1e-6);
    assert_eq!(&bytes[134..136], &0_u16.to_le_bytes());

    let clockwise = Mesh::new(
        vec![
            Vertex3::new([0.0, 0.0, 0.0], [255; 4]),
            Vertex3::new([0.0, 1.0, 0.0], [255; 4]),
            Vertex3::new([1.0, 0.0, 0.0], [255; 4]),
        ],
        vec![0, 1, 2],
    )
    .expect("clockwise");
    let clockwise_bytes = encode_stl_binary(&clockwise).expect("encode clockwise");
    let normal_z = f32::from_le_bytes(clockwise_bytes[92..96].try_into().unwrap());
    assert!((normal_z + 1.0).abs() < 1e-6);

    let parsed = parse_stl(&bytes).expect("parse binary STL");
    assert_positions_close(&parsed, &mesh);
    assert!(
        parsed
            .vertices
            .iter()
            .all(|v| v.color == [200, 200, 200, 255])
    );

    let path = temp_path("export-binary.stl");
    write_stl(&path, &mesh).expect("write binary STL");
    let loaded = read_stl(&path).expect("read binary STL");
    assert_positions_close(&loaded, &mesh);
    let _ = fs::remove_file(path);
}

#[test]
fn stl_ascii_round_trip_and_degenerate_normal() {
    let mesh = sample_mesh();
    let text = encode_stl_ascii(&mesh).expect("encode ASCII STL");
    assert!(text.starts_with("solid trit-viz\n"));
    assert!(text.contains("facet normal 0 0 1"));
    assert!(text.contains("endsolid trit-viz"));
    let parsed = parse_stl(text.as_bytes()).expect("parse ASCII STL");
    assert_eq!(parsed.indices, mesh.indices);
    for (a, b) in parsed.vertices.iter().zip(&mesh.vertices) {
        for axis in 0..3 {
            assert!((a.position[axis] - b.position[axis]).abs() < 1e-12);
        }
    }

    let path = temp_path("export-ascii.stl");
    write_stl_ascii(&path, &mesh).expect("write ASCII STL");
    let loaded = read_stl(&path).expect("read ASCII STL");
    assert_eq!(loaded.indices, mesh.indices);
    let _ = fs::remove_file(path);

    let degenerate = Mesh::new(
        vec![
            Vertex3::new([0.0, 0.0, 0.0], [0, 0, 0, 255]),
            Vertex3::new([1.0, 0.0, 0.0], [0, 0, 0, 255]),
            Vertex3::new([2.0, 0.0, 0.0], [0, 0, 0, 255]),
        ],
        vec![0, 1, 2],
    )
    .expect("degenerate mesh");
    let bytes = encode_stl_binary(&degenerate).expect("encode degenerate STL");
    assert_eq!(&bytes[84..96], &[0_u8; 12]);
    let ascii = encode_stl_ascii(&degenerate).expect("encode degenerate ASCII");
    assert!(ascii.contains("facet normal 0 0 0"));
}

#[test]
fn obj_round_trip_preserves_colors_and_precision() {
    let mesh = Mesh::new(
        vec![
            Vertex3::new([0.123456789012345, -2.5, 1e-9], [1, 0, 0, 255]),
            Vertex3::new([1.0, 0.0, 0.0], [255, 255, 255, 255]),
            Vertex3::new([0.0, 1.0, 0.0], [17, 128, 240, 255]),
        ],
        vec![0, 1, 2],
    )
    .expect("mesh");
    let text = encode_obj(&mesh).expect("encode OBJ");
    assert!(text.contains("\nf 1 2 3\n"));
    let parsed = parse_obj(&text).expect("parse OBJ");
    assert_eq!(parsed.indices, mesh.indices);
    for (a, b) in parsed.vertices.iter().zip(&mesh.vertices) {
        assert_eq!(a.position, b.position);
        assert_eq!(a.color, b.color);
    }

    let path = temp_path("export.obj");
    write_obj(&path, &mesh).expect("write OBJ");
    let loaded = read_obj(&path).expect("read OBJ");
    assert_eq!(loaded.vertices, mesh.vertices);
    assert_eq!(loaded.indices, mesh.indices);
    let _ = fs::remove_file(path);
}

#[test]
fn ply_binary_round_trip_preserves_colors() {
    let mesh = sample_mesh();
    let bytes = encode_ply_binary(&mesh).expect("encode binary PLY");
    let end = bytes
        .windows(b"end_header\n".len())
        .position(|window| window == b"end_header\n")
        .expect("PLY header terminator")
        + b"end_header\n".len();
    let header = std::str::from_utf8(&bytes[..end]).expect("header");
    assert!(header.contains("format binary_little_endian 1.0"));
    assert!(header.contains("property list uchar int vertex_indices"));
    let parsed = parse_ply_binary(&bytes).expect("parse binary PLY");
    assert_positions_close(&parsed, &mesh);
    assert_eq!(parsed.indices, mesh.indices);
    for (a, b) in parsed.vertices.iter().zip(&mesh.vertices) {
        assert_eq!(a.color, b.color);
    }

    let path = temp_path("export.ply");
    write_ply_binary(&path, &mesh).expect("write binary PLY");
    let loaded = read_ply_binary(&path).expect("read binary PLY");
    assert_eq!(loaded.indices, mesh.indices);
    let _ = fs::remove_file(path);
}

#[test]
fn mesh_export_rejects_invalid_topology() {
    let empty = Mesh::new(vec![], vec![]).expect("empty mesh");
    for error in [
        encode_stl_binary(&empty).expect_err("empty STL"),
        encode_stl_ascii(&empty).expect_err("empty ASCII STL"),
        encode_obj(&empty).expect_err("empty OBJ"),
        encode_ply_binary(&empty).expect_err("empty PLY"),
    ] {
        assert!(error.to_string().contains("no triangles"));
    }

    let trunc = Mesh {
        vertices: vec![
            Vertex3::new([0.0, 0.0, 0.0], [255; 4]),
            Vertex3::new([1.0, 0.0, 0.0], [255; 4]),
        ],
        indices: vec![0, 1],
    };
    assert!(
        encode_stl_binary(&trunc)
            .unwrap_err()
            .to_string()
            .contains("multiple of 3")
    );

    let bad_index = Mesh {
        vertices: vec![Vertex3::new([0.0, 0.0, 0.0], [255; 4])],
        indices: vec![0, 1, 2],
    };
    assert!(
        encode_stl_binary(&bad_index)
            .unwrap_err()
            .to_string()
            .contains("out of range")
    );

    let non_finite = Mesh {
        vertices: vec![
            Vertex3::new([f64::NAN, 0.0, 0.0], [255; 4]),
            Vertex3::new([1.0, 0.0, 0.0], [255; 4]),
            Vertex3::new([0.0, 1.0, 0.0], [255; 4]),
        ],
        indices: vec![0, 1, 2],
    };
    assert!(
        encode_obj(&non_finite)
            .unwrap_err()
            .to_string()
            .contains("non-finite")
    );
}

#[test]
fn stl_and_ply_reject_f32_overflow_while_obj_keeps_precision() {
    let huge = Mesh::new(
        vec![
            Vertex3::new([1e300, 0.0, 0.0], [255, 255, 255, 255]),
            Vertex3::new([0.0, 1.0, 0.0], [255, 255, 255, 255]),
            Vertex3::new([0.0, 0.0, 1.0], [255, 255, 255, 255]),
        ],
        vec![0, 1, 2],
    )
    .expect("mesh");
    assert!(
        encode_stl_binary(&huge)
            .unwrap_err()
            .to_string()
            .contains("f32")
    );
    assert!(
        encode_ply_binary(&huge)
            .unwrap_err()
            .to_string()
            .contains("f32")
    );
    let text = encode_obj(&huge).expect("OBJ keeps f64");
    let parsed = parse_obj(&text).expect("parse OBJ with high precision");
    assert_eq!(parsed.vertices[0].position[0], 1e300);
}

#[test]
fn mesh_export_writers_report_io_errors() {
    let mesh = sample_mesh();
    assert!(write_stl(temp_path("missing/dir/a.stl"), &mesh).is_err());
    assert!(write_stl_ascii(temp_path("missing/dir/a.stl"), &mesh).is_err());
    assert!(write_obj(temp_path("missing/dir/a.obj"), &mesh).is_err());
    assert!(write_ply_binary(temp_path("missing/dir/a.ply"), &mesh).is_err());
}
