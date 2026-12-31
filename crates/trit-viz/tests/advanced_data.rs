use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use trit_viz::{
    ColorMapPreset, Image, LineBatch, color_map_from_name, contour_line_batch, contour_segments,
    encode_bmp, encode_png, parse_csv_matrix, parse_ply_binary, parse_stl, quiver, read_csv_matrix,
    read_ply_binary, read_stl, streamlines, write_bmp, write_png,
};

fn temp_path(name: &str) -> PathBuf {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("clock")
        .as_nanos();
    std::env::temp_dir().join(format!("trit-viz-{name}-{}-{nanos}", std::process::id()))
}

fn binary_ply() -> Vec<u8> {
    let mut bytes = Vec::new();
    bytes.extend_from_slice(
        b"ply\nformat binary_little_endian 1.0\ncomment test\n\
          element vertex 4\nproperty float x\nproperty float y\nproperty float z\n\
          property uchar red\nproperty uchar green\nproperty uchar blue\n\
          element face 2\nproperty list uchar int vertex_indices\nend_header\n",
    );
    let vertices = [
        ([0.0_f32, 0.0, 0.0], [255_u8, 0, 0]),
        ([1.0, 0.0, 0.0], [0, 255, 0]),
        ([0.0, 1.0, 0.0], [0, 0, 255]),
        ([0.0, 0.0, 1.0], [200, 200, 200]),
    ];
    for (position, color) in vertices {
        for coordinate in position {
            bytes.extend_from_slice(&coordinate.to_le_bytes());
        }
        bytes.extend_from_slice(&color);
    }
    for face in [[0_i32, 1, 2], [0, 1, 3]] {
        bytes.push(3);
        for index in face {
            bytes.extend_from_slice(&index.to_le_bytes());
        }
    }
    bytes
}

fn binary_stl(header_prefix: &[u8]) -> Vec<u8> {
    let mut bytes = vec![0_u8; 84];
    bytes[..header_prefix.len()].copy_from_slice(header_prefix);
    bytes[80..84].copy_from_slice(&1_u32.to_le_bytes());
    bytes.extend_from_slice(&[0_u8; 12]);
    for vertex in [[0.0_f32, 0.0, 0.0], [2.0, 0.0, 0.0], [0.0, 2.0, 0.0]] {
        for coordinate in vertex {
            bytes.extend_from_slice(&coordinate.to_le_bytes());
        }
    }
    bytes.extend_from_slice(&0_u16.to_le_bytes());
    bytes
}

#[test]
fn binary_ply_parses_vertices_colors_faces_and_files() {
    let mesh = parse_ply_binary(&binary_ply()).expect("binary PLY");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.indices, vec![0, 1, 2, 0, 1, 3]);
    assert_eq!(mesh.vertices[0].color, [255, 0, 0, 255]);
    assert_eq!(mesh.vertices[3].position, [0.0, 0.0, 1.0]);
    let path = temp_path("mesh.ply");
    fs::write(&path, binary_ply()).expect("write PLY");
    let loaded = read_ply_binary(&path).expect("read PLY");
    let _ = fs::remove_file(&path);
    assert_eq!(loaded, mesh);
}

#[test]
fn binary_ply_rejects_unsupported_or_malformed_input() {
    let ascii = "ply\nformat ascii 1.0\nelement vertex 0\nend_header\n";
    assert!(parse_ply_binary(ascii.as_bytes()).is_err());
    let big_endian = "ply\nformat binary_big_endian 1.0\nelement vertex 1\nproperty float x\nproperty float y\nproperty float z\nend_header\n";
    assert!(parse_ply_binary(big_endian.as_bytes()).is_err());
    let mut truncated = binary_ply();
    truncated.truncate(truncated.len() - 3);
    assert!(parse_ply_binary(&truncated).is_err());
    let mut bad_index = binary_ply();
    let index_offset = bad_index.len() - 4;
    bad_index[index_offset..].copy_from_slice(&99_i32.to_le_bytes());
    assert!(parse_ply_binary(&bad_index).is_err());
    assert!(parse_ply_binary(b"not a ply").is_err());
}

#[test]
fn stl_ascii_binary_and_tricky_header_are_parsed() {
    let ascii = "solid test\nfacet normal 0 0 1\nouter loop\n\
                 vertex 0 0 0\nvertex 1 0 0\nvertex 0 1 0\n\
                 endloop\nendfacet\nendsolid test\n";
    let mesh = parse_stl(ascii.as_bytes()).expect("ASCII STL");
    assert_eq!(mesh.vertices.len(), 3);
    assert_eq!(mesh.indices, vec![0, 1, 2]);
    assert_eq!(mesh.vertices[1].position, [1.0, 0.0, 0.0]);

    let binary = binary_stl(b"solid tricky binary header");
    let mesh = parse_stl(&binary).expect("binary STL");
    assert_eq!(mesh.vertices.len(), 3);
    assert_eq!(mesh.indices, vec![0, 1, 2]);
    assert_eq!(mesh.vertices[1].position, [2.0, 0.0, 0.0]);
    assert!(parse_stl(&binary[..binary.len() - 1]).is_err());
    assert!(parse_stl(b"solid empty\nendsolid empty\n").is_err());
    assert!(parse_stl(b"solid broken\nvertex 1 2\n").is_err());

    let path = temp_path("mesh.stl");
    fs::write(&path, &binary).expect("write STL");
    let loaded = read_stl(&path).expect("read STL");
    let _ = fs::remove_file(&path);
    assert_eq!(loaded.vertices.len(), 3);
}

#[test]
fn csv_matrix_handles_comments_rectangles_and_errors() {
    let rows = parse_csv_matrix("# comment\n1, 2, 3\n\n 4,5,6 \n").expect("CSV");
    assert_eq!(rows, vec![vec![1.0, 2.0, 3.0], vec![4.0, 5.0, 6.0]]);
    assert!(parse_csv_matrix("").is_err());
    assert!(parse_csv_matrix("# only comments\n").is_err());
    assert!(parse_csv_matrix("1,2\n3\n").is_err());
    assert!(parse_csv_matrix("1,abc\n").is_err());
    assert!(parse_csv_matrix("1,,2\n").is_err());
    assert!(parse_csv_matrix("1,NaN\n").is_err());
    assert!(parse_csv_matrix("1,inf\n").is_err());

    let path = temp_path("matrix.csv");
    fs::write(&path, "1,2\n3,4\n").expect("write CSV");
    let loaded = read_csv_matrix(&path).expect("read CSV");
    let _ = fs::remove_file(&path);
    assert_eq!(loaded, vec![vec![1.0, 2.0], vec![3.0, 4.0]]);
    assert!(read_csv_matrix(temp_path("missing.csv")).is_err());
}

#[test]
fn contour_quiver_and_streamlines_produce_valid_geometry() {
    let values = [0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0];
    let segments = contour_segments(&values, 3, 3, 0.5).expect("segments");
    assert_eq!(segments.len(), 4);
    for (a, b) in &segments {
        assert!(a[0] >= 0.0 && a[0] <= 2.0 && a[1] >= 0.0 && a[1] <= 2.0);
        assert!(b[0] >= 0.0 && b[0] <= 2.0 && b[1] >= 0.0 && b[1] <= 2.0);
        assert!((a[0] - b[0]).abs() + (a[1] - b[1]).abs() > 1e-9);
        assert!(
            (a[0] - 1.0).abs() < 1e-9 || (a[1] - 1.0).abs() < 1e-9,
            "contour point {a:?} is not adjacent to peak"
        );
    }
    let lines = contour_line_batch(
        &values,
        3,
        3,
        0.5,
        |x, y| [x, y, 0.5],
        [255, 255, 255, 255],
        2,
    )
    .expect("contour batch");
    assert_eq!(lines.vertices.len(), 8);
    assert_eq!(lines.indices.len(), 8);
    assert!(contour_segments(&values, 1, 3, 0.5).is_err());
    assert!(contour_segments(&values, 3, 3, f64::NAN).is_err());
    assert!(contour_segments(&[0.0; 3], 2, 2, 0.5).is_err());

    let arrows = quiver(
        &[[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]],
        &[[1.0, 0.0, 0.0], [0.0, -1.0, 0.0]],
        2.0,
        [255, 0, 0, 255],
        1,
    )
    .expect("quiver");
    assert_eq!(arrows.vertices.len(), 4);
    assert_eq!(arrows.vertices[1].position, [2.0, 0.0, 0.0]);
    assert_eq!(arrows.vertices[3].position, [1.0, 0.0, 3.0]);
    assert!(arrows.indices.chunks(2).all(|pair| pair.len() == 2));
    assert!(quiver(&[[0.0; 3]], &[], 1.0, [255; 4], 1).is_err());

    let field = [[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [2.0, 0.0, 0.0]];
    let vectors = [[1.0, 0.0, 0.0]; 3];
    let paths = streamlines(
        &field,
        &vectors,
        &[[0.1, 0.0, 0.0]],
        0.5,
        3,
        [0, 255, 255, 255],
        1,
    )
    .expect("streamline");
    assert_eq!(paths.vertices.len(), 4);
    assert_eq!(paths.indices, vec![0, 1, 1, 2, 2, 3]);
    let positions: Vec<[f64; 3]> = paths
        .vertices
        .iter()
        .map(|vertex| vertex.position)
        .collect();
    assert_eq!(positions[0], [0.1, 0.0, 0.0]);
    assert!((positions[3][0] - 1.6).abs() < 1e-9);
    assert!(streamlines(&field, &vectors, &[[0.0; 3]], 0.0, 1, [255; 4], 1).is_err());
    assert!(streamlines(&field, &vectors, &[[0.0; 3]], 1.0, 0, [255; 4], 1).is_err());
    let zero = streamlines(
        &[[0.0, 0.0, 0.0]],
        &[[0.0, 0.0, 0.0]],
        &[[0.0; 3]],
        1.0,
        2,
        [255; 4],
        1,
    )
    .expect("zero field");
    assert!(zero.vertices.is_empty());
    assert!(LineBatch::new(vec![], vec![], 1).is_ok());
}

#[test]
fn color_map_presets_build_and_lookup() {
    let all = ColorMapPreset::all();
    assert_eq!(all.len(), 7);
    for preset in all {
        let map = preset.build();
        let mut previous = map.sample(0.0);
        assert_eq!(previous[3], 255);
        for step in 1..=8 {
            let color = map.sample(step as f64 / 8.0);
            assert_eq!(color[3], 255);
            assert_ne!(color, [0, 0, 0, 255]);
            previous = color;
        }
        assert_eq!(map.sample(1.0), previous);
        let by_name = color_map_from_name(preset.name()).expect("lookup");
        assert_eq!(by_name, preset.build());
        assert_eq!(map.sample(-1.0), map.sample(0.0));
        assert_eq!(map.sample(2.0), map.sample(1.0));
        assert_eq!(map.sample(f64::NAN), map.sample(0.0));
    }
    assert_eq!(
        color_map_from_name(" Plasma ").expect("plasma"),
        ColorMapPreset::Plasma.build()
    );
    assert!(color_map_from_name("nope").is_err());
}

fn png_chunks(bytes: &[u8]) -> Vec<(String, Vec<u8>)> {
    assert_eq!(&bytes[..8], b"\x89PNG\r\n\x1a\n");
    let mut chunks = Vec::new();
    let mut offset = 8;
    while offset < bytes.len() {
        let length =
            u32::from_be_bytes(bytes[offset..offset + 4].try_into().expect("len")) as usize;
        let kind = std::str::from_utf8(&bytes[offset + 4..offset + 8]).expect("kind");
        let data = bytes[offset + 8..offset + 8 + length].to_vec();
        let crc_offset = offset + 8 + length;
        let crc = u32::from_be_bytes(bytes[crc_offset..crc_offset + 4].try_into().expect("crc"));
        let mut value = 0xFFFF_FFFF_u32;
        for &byte in &bytes[offset + 4..crc_offset] {
            value ^= u32::from(byte);
            for _ in 0..8 {
                value = if value & 1 != 0 {
                    (value >> 1) ^ 0xEDB8_8320
                } else {
                    value >> 1
                };
            }
        }
        assert_eq!(crc, value ^ 0xFFFF_FFFF, "chunk {} CRC", kind);
        chunks.push((kind.to_owned(), data));
        offset = crc_offset + 4;
    }
    chunks
}

fn decode_png_rgba(bytes: &[u8]) -> (u16, u16, Vec<u8>) {
    let chunks = png_chunks(bytes);
    let ihdr = &chunks[0].1;
    assert_eq!(chunks[0].0, "IHDR");
    assert_eq!(ihdr.len(), 13);
    assert_eq!(&ihdr[8..13], &[8, 6, 0, 0, 0]);
    let width = u16::try_from(u32::from_be_bytes(ihdr[..4].try_into().expect("w"))).expect("w16");
    let height = u16::try_from(u32::from_be_bytes(ihdr[4..8].try_into().expect("h"))).expect("h16");
    let mut zlib = Vec::new();
    for (kind, data) in chunks {
        if kind == "IDAT" {
            zlib.extend_from_slice(&data);
        }
    }
    assert_eq!(&zlib[..2], &[0x78, 0x01]);
    let mut raw = Vec::new();
    let mut offset = 2;
    loop {
        let header = zlib[offset];
        assert_eq!(header & 0b110, 0, "expected stored deflate block");
        let length = usize::from(u16::from_le_bytes([zlib[offset + 1], zlib[offset + 2]]));
        let complement = u16::from_le_bytes([zlib[offset + 3], zlib[offset + 4]]);
        assert_eq!(complement, !(length as u16));
        raw.extend_from_slice(&zlib[offset + 5..offset + 5 + length]);
        offset += 5 + length;
        if header & 1 != 0 {
            break;
        }
    }
    assert_eq!(offset + 4, zlib.len());
    let mut pixels = Vec::new();
    let stride = usize::from(width) * 4 + 1;
    assert_eq!(raw.len(), stride * usize::from(height));
    for row in raw.chunks(stride) {
        assert_eq!(row[0], 0, "filter type");
        pixels.extend_from_slice(&row[1..]);
    }
    (width, height, pixels)
}

#[test]
fn png_encoder_emits_valid_stored_deflate_and_unpremultiplies() {
    let mut image = Image::new(2, 2, [0, 0, 0, 0]).expect("image");
    image.rgba = vec![
        10, 20, 30, 255, 40, 50, 60, 255, 70, 80, 90, 255, 64, 32, 16, 128,
    ];
    let bytes = encode_png(&image).expect("encode PNG");
    let (width, height, pixels) = decode_png_rgba(&bytes);
    assert_eq!((width, height), (2, 2));
    assert_eq!(&pixels[..3], &[10, 20, 30]);
    assert_eq!(&pixels[4..7], &[40, 50, 60]);
    assert_eq!(&pixels[8..11], &[70, 80, 90]);
    assert_eq!(&pixels[12..16], &[128, 64, 32, 128]);

    let path = temp_path("image.png");
    write_png(&path, &image).expect("write PNG");
    let written = fs::read(&path).expect("read PNG");
    let _ = fs::remove_file(&path);
    assert_eq!(written, bytes);
    assert!(write_png(temp_path("no-such-dir/image.png"), &image).is_err());

    let opaque = Image::new(1, 1, [1, 2, 3, 255]).expect("opaque");
    let encoded = encode_png(&opaque).expect("opaque PNG");
    let (_, _, decoded) = decode_png_rgba(&encoded);
    assert_eq!(decoded, vec![1, 2, 3, 255]);
}

#[test]
fn bmp_encoder_emits_24bit_rows_with_white_flattening() {
    let mut image = Image::new(3, 2, [0, 0, 0, 0]).expect("image");
    image.rgba = vec![
        10, 20, 30, 255, 40, 50, 60, 255, 64, 32, 16, 128, // top row (y=0)
        70, 80, 90, 255, 100, 110, 120, 255, 0, 0, 0, 0, // bottom row (y=1)
    ];
    let bytes = encode_bmp(&image).expect("encode BMP");
    assert_eq!(&bytes[..2], b"BM");
    assert_eq!(
        u32::from_le_bytes(bytes[2..6].try_into().expect("size")) as usize,
        bytes.len()
    );
    assert_eq!(
        u32::from_le_bytes(bytes[10..14].try_into().expect("offset")),
        54
    );
    assert_eq!(i32::from_le_bytes(bytes[18..22].try_into().expect("w")), 3);
    assert_eq!(i32::from_le_bytes(bytes[22..26].try_into().expect("h")), 2);
    assert_eq!(
        u16::from_le_bytes(bytes[28..30].try_into().expect("bpp")),
        24
    );
    // 3 像素 × 3 字节 = 9，按 4 字节对齐到 12 字节/行。
    assert_eq!(bytes.len(), 54 + 12 * 2);
    let first_row = &bytes[54..66];
    assert_eq!(&first_row[..3], &[90, 80, 70]); // 底行 y=1, x=0 (BGR)
    assert_eq!(&first_row[3..6], &[120, 110, 100]);
    assert_eq!(&first_row[6..9], &[255, 255, 255]); // 透明黑按白底展平
    assert_eq!(&first_row[9..12], &[0, 0, 0]); // 行对齐填充
    let second_row = &bytes[66..78];
    assert_eq!(&second_row[..3], &[30, 20, 10]); // 顶行 y=0, x=0
    assert_eq!(&second_row[3..6], &[60, 50, 40]);
    assert_eq!(&second_row[6..9], &[143, 159, 191]); // premul 64 + (255-128)
    assert_eq!(&second_row[9..12], &[0, 0, 0]);

    let path = temp_path("image.bmp");
    write_bmp(&path, &image).expect("write BMP");
    let written = fs::read(&path).expect("read BMP");
    let _ = fs::remove_file(&path);
    assert_eq!(written, bytes);
    assert!(write_bmp(temp_path("no-such-dir/image.bmp"), &image).is_err());
}
