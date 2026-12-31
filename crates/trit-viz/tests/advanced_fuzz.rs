use trit_viz::{
    Font, Mesh, Vertex3, parse_csv_matrix, parse_obj, parse_ply, parse_ply_binary, parse_stl,
};

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed.max(1))
    }

    fn next(&mut self) -> u64 {
        let mut value = self.0;
        value ^= value << 13;
        value ^= value >> 7;
        value ^= value << 17;
        self.0 = value;
        value
    }

    fn below(&mut self, limit: usize) -> usize {
        (self.next() as usize) % limit
    }

    fn bytes(&mut self, max_len: usize) -> Vec<u8> {
        let len = self.below(max_len + 1);
        (0..len).map(|_| (self.next() & 0xFF) as u8).collect()
    }

    fn token_text(&mut self, max_len: usize) -> String {
        const ALPHABET: &[u8] = b"v f#/-0123456789.eE+naninf\t\r\n\x00xyzrgb";
        let len = self.below(max_len + 1);
        (0..len)
            .map(|_| char::from(ALPHABET[self.below(ALPHABET.len())]))
            .collect()
    }
}
#[test]
fn broken_obj_ply_and_stl_inputs_never_panic() {
    let mut rng = Rng::new(0x9E37_79B9_7F4A_7C15);
    let mut exercised = 0_usize;
    for _ in 0..250 {
        let text = rng.token_text(180);
        let _ = parse_obj(&text);
        let _ = parse_ply(&text);
        exercised += 2;
    }
    for _ in 0..250 {
        let bytes = rng.bytes(360);
        let _ = parse_ply_binary(&bytes);
        let _ = parse_stl(&bytes);
        exercised += 2;
    }
    assert_eq!(exercised, 1000);
}
#[test]
fn mutated_valid_mesh_files_never_panic() {
    let mut rng = Rng::new(0xD1B5_4A32_D192_ED03);
    let mut ply = Vec::new();
    ply.extend_from_slice(
        b"ply\nformat binary_little_endian 1.0\nelement vertex 3\n\
          property float x\nproperty float y\nproperty float z\n\
          element face 1\nproperty list uchar int vertex_indices\nend_header\n",
    );
    for vertex in [[0.0_f32, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]] {
        for coordinate in vertex {
            ply.extend_from_slice(&coordinate.to_le_bytes());
        }
    }
    ply.push(3);
    for index in [0_i32, 1, 2] {
        ply.extend_from_slice(&index.to_le_bytes());
    }
    assert!(parse_ply_binary(&ply).is_ok());

    let mut stl = vec![0_u8; 84];
    stl[80..84].copy_from_slice(&1_u32.to_le_bytes());
    stl.extend_from_slice(&[0_u8; 12]);
    for vertex in [[0.0_f32, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0]] {
        for coordinate in vertex {
            stl.extend_from_slice(&coordinate.to_le_bytes());
        }
    }
    stl.extend_from_slice(&0_u16.to_le_bytes());
    assert!(parse_stl(&stl).is_ok());

    for _ in 0..150 {
        let mut mutated_ply = ply.clone();
        for _ in 0..1 + rng.below(4) {
            let index = rng.below(mutated_ply.len());
            mutated_ply[index] ^= 1 << rng.below(8);
        }
        if rng.below(3) == 0 {
            mutated_ply.truncate(rng.below(mutated_ply.len()));
        }
        let _ = parse_ply_binary(&mutated_ply);

        let mut mutated_stl = stl.clone();
        for _ in 0..1 + rng.below(4) {
            let index = rng.below(mutated_stl.len());
            mutated_stl[index] ^= 1 << rng.below(8);
        }
        if rng.below(3) == 0 {
            mutated_stl.truncate(rng.below(mutated_stl.len()));
        }
        let _ = parse_stl(&mutated_stl);
    }
}
#[test]
fn random_valid_obj_and_csv_round_trip() {
    let mut rng = Rng::new(0x1234_5678_9ABC_DEF1);
    for case in 0..80 {
        let count = 1 + rng.below(6);
        let vertices: Vec<[f64; 3]> = (0..count)
            .map(|_| {
                [
                    (rng.below(2001) as f64 - 1000.0) / 37.0,
                    (rng.below(2001) as f64 - 1000.0) / 37.0,
                    (rng.below(2001) as f64 - 1000.0) / 37.0,
                ]
            })
            .collect();
        let mut source = String::new();
        for vertex in &vertices {
            source.push_str(&format!("v {} {} {}\n", vertex[0], vertex[1], vertex[2]));
        }
        let mut expected_indices = Vec::new();
        if count >= 3 {
            for _ in 0..1 + rng.below(3) {
                let a = rng.below(count);
                let b = rng.below(count);
                let c = rng.below(count);
                if a == b || b == c || a == c {
                    continue;
                }
                source.push_str(&format!("f {} {} {}\n", a + 1, b + 1, c + 1));
                expected_indices.extend_from_slice(&[a as u32, b as u32, c as u32]);
            }
        }
        let mesh = parse_obj(&source).unwrap_or_else(|error| panic!("case {case}: {error}"));
        assert_eq!(mesh.vertices.len(), count);
        for (vertex, expected) in mesh.vertices.iter().zip(&vertices) {
            assert_eq!(&vertex.position, expected);
        }
        assert_eq!(mesh.indices, expected_indices);

        let rows = 1 + rng.below(4);
        let columns = 1 + rng.below(4);
        let mut csv = String::from("# generated\n");
        let mut expected = Vec::new();
        for _ in 0..rows {
            let values: Vec<f64> = (0..columns)
                .map(|_| (rng.below(2001) as f64 - 1000.0) / 16.0)
                .collect();
            csv.push_str(
                &values
                    .iter()
                    .map(|value| value.to_string())
                    .collect::<Vec<_>>()
                    .join(","),
            );
            csv.push('\n');
            expected.push(values);
        }
        assert_eq!(parse_csv_matrix(&csv).expect("csv"), expected);
    }
}
#[test]
fn random_valid_binary_stl_and_meshes_keep_invariants() {
    let mut rng = Rng::new(0xDEAD_BEEF_CAFE_BABE);
    for _ in 0..40 {
        let triangle_count = 1 + rng.below(5);
        let mut bytes = vec![0_u8; 84];
        bytes[80..84].copy_from_slice(&(triangle_count as u32).to_le_bytes());
        for _ in 0..triangle_count {
            bytes.extend_from_slice(&[0_u8; 12]);
            for _ in 0..9 {
                let value = (rng.below(11) as i32 - 5) as f32;
                bytes.extend_from_slice(&value.to_le_bytes());
            }
            bytes.extend_from_slice(&0_u16.to_le_bytes());
        }
        let mesh = parse_stl(&bytes).expect("binary STL");
        assert_eq!(mesh.indices.len(), triangle_count * 3);
        assert!(mesh.vertices.len() <= triangle_count * 3);
        assert!(
            mesh.indices
                .iter()
                .all(|&index| (index as usize) < mesh.vertices.len())
        );
        assert!(
            mesh.vertices
                .iter()
                .all(|vertex| vertex.position.iter().all(|value| value.is_finite()))
        );
    }

    for _ in 0..40 {
        let count = 3 + rng.below(5);
        let vertices: Vec<Vertex3> = (0..count)
            .map(|_| {
                Vertex3::new(
                    [
                        rng.below(13) as f64 - 6.0,
                        rng.below(13) as f64 - 6.0,
                        rng.below(13) as f64 - 6.0,
                    ],
                    [255, 255, 255, 255],
                )
            })
            .collect();
        let mut indices = Vec::new();
        for _ in 0..1 + rng.below(4) {
            indices.extend_from_slice(&[
                rng.below(count) as u32,
                rng.below(count) as u32,
                rng.below(count) as u32,
            ]);
        }
        let mesh = Mesh::new(vertices, indices).expect("valid mesh");
        assert_eq!(mesh.indices.len() % 3, 0);
        let normals = trit_viz::face_normals(&mesh).expect("face normals");
        assert_eq!(normals.len(), mesh.indices.len() / 3);
        for normal in normals {
            let length = (normal[0].powi(2) + normal[1].powi(2) + normal[2].powi(2)).sqrt();
            assert!((length - 1.0).abs() < 1e-12);
        }
    }
}
#[test]
fn binary_ply_variable_faces_fan_triangulate() {
    let mut bytes = Vec::new();
    bytes.extend_from_slice(
        b"ply\nformat binary_little_endian 1.0\nelement vertex 4\n\
          property double x\nproperty float y\nproperty float z\n\
          element face 1\nproperty list uint8 int32 vertex_indices\nend_header\n",
    );
    for (x, y, z) in [
        (0.0_f64, 0.0_f32, 0.0_f32),
        (1.0, 0.0, 0.0),
        (1.0, 1.0, 0.0),
        (0.0, 1.0, 0.0),
    ] {
        bytes.extend_from_slice(&x.to_le_bytes());
        bytes.extend_from_slice(&y.to_le_bytes());
        bytes.extend_from_slice(&z.to_le_bytes());
    }
    bytes.push(4);
    for index in [0_i32, 1, 2, 3] {
        bytes.extend_from_slice(&index.to_le_bytes());
    }
    let mesh = parse_ply_binary(&bytes).expect("quad PLY");
    assert_eq!(mesh.vertices.len(), 4);
    assert_eq!(mesh.indices, vec![0, 1, 2, 0, 2, 3]);
}
#[test]
fn broken_and_mutated_fonts_never_panic() {
    let mut rng = Rng::new(0x0BAD_F00D_DEAD_BEEF);
    for _ in 0..200 {
        let bytes = rng.bytes(600);
        let _ = Font::parse(&bytes);
    }
    let fixture = std::fs::read(
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/test_font.ttf"),
    )
    .expect("font fixture");
    for _ in 0..200 {
        let mut mutated = fixture.clone();
        for _ in 0..1 + rng.below(6) {
            let index = rng.below(mutated.len());
            mutated[index] ^= 1 << rng.below(8);
        }
        if rng.below(3) == 0 {
            mutated.truncate(rng.below(mutated.len()));
        }
        if let Ok(font) = Font::parse(&mutated) {
            let _ = font.glyph_bitmap('A', 16);
            let _ = font.glyph_bitmap('é', 18);
            let _ = font.advance('μ', 12);
        }
    }
}
