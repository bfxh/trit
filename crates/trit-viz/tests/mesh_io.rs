use trit_viz::{parse_obj, parse_ply, read_obj, read_ply};

#[test]
fn obj_parser_supports_quads_negative_indices_and_colors() {
    let mesh = parse_obj(
        "\
# square with per-vertex color
v 0 0 0 1 0 0
v 1 0 0 0 1 0
v 1 1 0 0 0 1
v 0 1 0 0.5 0.5 0.5
f 1 2 3 -1
",
    )
    .expect("obj");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.vertices[0].color, [255, 0, 0, 255]);
    assert_eq!(mesh.vertices[1].color, [0, 255, 0, 255]);
    assert_eq!(mesh.vertices[2].color, [0, 0, 255, 255]);
    assert_eq!(mesh.vertices[3].color, [128, 128, 128, 255]);
    assert_eq!(mesh.indices, vec![0, 1, 2, 0, 2, 3]);
}

#[test]
fn obj_parser_handles_uv_normals_and_default_colors() {
    let mesh = parse_obj(
        "\
v 0 0 0
v 1 0 0
v 0 1 0
vt 0 0
vn 0 0 1
f 1/1/1 2/1/1 3/1/1
",
    )
    .expect("obj");
    assert_eq!(mesh.vertices.len(), 3);
    assert_eq!(mesh.vertices[0].color, [200, 200, 200, 255]);
    assert_eq!(mesh.indices, vec![0, 1, 2]);

    let raw =
        parse_obj("v 0 0 0 255 16 0\nv 1 0 0 255 0 16\nv 0 1 0 0 255 16\nf 1 2 3\n").expect("obj");
    assert_eq!(raw.vertices[0].color, [255, 16, 0, 255]);
}

#[test]
fn obj_parser_rejects_malformed_input() {
    assert!(parse_obj("").is_err());
    assert!(parse_obj("f 1 2 3").is_err());
    assert!(parse_obj("v a b c").is_err());
    assert!(parse_obj("v 0 0 0\nf 0 1 1").is_err());
    assert!(parse_obj("v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2").is_err());
    assert!(parse_obj("v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 99").is_err());
}

#[test]
fn ply_parser_reads_ascii_vertices_faces_and_colors() {
    let mesh = parse_ply(
        "\
ply
format ascii 1.0
comment square
element vertex 4
property float x
property float y
property float z
property uchar red
property uchar green
property uchar blue
element face 1
property list uchar int vertex_indices
end_header
0 0 0 255 0 0
1 0 0 0 255 0
1 1 0 0 0 255
0 1 0 255 255 255
4 0 1 2 3
",
    )
    .expect("ply");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.vertices[1].position, [1.0, 0.0, 0.0]);
    assert_eq!(mesh.vertices[2].color, [0, 0, 255, 255]);
    assert_eq!(mesh.indices, vec![0, 1, 2, 0, 2, 3]);
}

#[test]
fn ply_parser_handles_float_colors_and_rejects_bad_data() {
    let float_colors = parse_ply(
        "\
ply
format ascii 1.0
element vertex 3
property float x
property float y
property float z
property float red
property float green
property float blue
element face 1
property list uchar int vertex_indices
end_header
0 0 0 1 0 0
1 0 0 0 1 0
0 1 0 0 0 1
3 0 1 2
",
    )
    .expect("ply");
    assert_eq!(float_colors.vertices[0].color, [255, 0, 0, 255]);
    assert_eq!(float_colors.vertices[2].color, [0, 0, 255, 255]);

    let binary = "ply\nformat binary_little_endian 1.0\nelement vertex 1\nend_header\n";
    assert!(parse_ply(binary).is_err());
    assert!(parse_ply("not ply").is_err());
    assert!(parse_ply("ply\nformat ascii 1.0\nend_header\n").is_err());
    assert!(parse_ply(
        "ply\nformat ascii 1.0\nelement vertex 1\nproperty float y\nproperty float z\nelement face 0\nproperty list uchar int vertex_indices\nend_header\n0 0\n"
    )
    .is_err());
    assert!(parse_ply(
        "ply\nformat ascii 1.0\nelement vertex 1\nproperty float x\nproperty float y\nproperty float z\nelement face 1\nproperty list uchar int vertex_indices\nend_header\n0 0 0\n"
    )
    .is_err());
    assert!(parse_ply(
        "ply\nformat ascii 1.0\nelement vertex 1\nproperty float x\nproperty float y\nproperty float z\nelement face 1\nproperty list uchar int vertex_indices\nend_header\n0 0 0\n3 0 0 5\n"
    )
    .is_err());
}

#[test]
fn read_obj_and_read_ply_report_missing_paths() {
    let obj = read_obj("trit-viz-definitely-missing.obj").expect_err("missing obj");
    assert!(obj.message().contains("cannot read"));
    let ply = read_ply("trit-viz-definitely-missing.ply").expect_err("missing ply");
    assert!(ply.message().contains("cannot read"));
}
