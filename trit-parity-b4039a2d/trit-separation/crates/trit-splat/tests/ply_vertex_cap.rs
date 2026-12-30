//! PLY 顶点数上限 / 数据段长度溢出（#768）。

use trit_splat::SplatError;
use trit_splat::ply::parse_ply;

fn ply(count: usize) -> Vec<u8> {
    let mut out = format!("ply\nformat binary_little_endian 1.0\nelement vertex {count}\n");
    for prop in [
        "x", "y", "z", "f_dc_0", "f_dc_1", "f_dc_2", "opacity", "scale_0", "scale_1", "scale_2",
        "rot_0", "rot_1", "rot_2", "rot_3",
    ] {
        out.push_str(&format!("property float {prop}\n"));
    }
    out.push_str("end_header\n");
    out.into_bytes()
}

#[test]
fn rejects_huge_vertex_count_before_allocation() {
    for count in [5_000_001usize, 329_406_144_173_384_851usize] {
        assert!(matches!(
            parse_ply(&ply(count)),
            Err(SplatError::TooManyVertices(n)) if n == count
        ));
    }
}

#[test]
fn accepts_zero_vertices() {
    assert!(parse_ply(&ply(0)).is_ok());
}
