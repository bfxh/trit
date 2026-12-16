//! PLY 伪 rot 兼容：rot_2 / rot_3 缺失时必须按 0 处理，不得 unwrap panic。

use trit_splat::ply::parse_ply;

fn ply(props: &[&str]) -> Vec<u8> {
    let mut head = String::from(
        "ply\nformat binary_little_endian 1.0\nelement vertex 1\n\
         property float x\nproperty float y\nproperty float z\n\
         property float f_dc_0\nproperty float f_dc_1\nproperty float f_dc_2\n\
         property float opacity\nproperty float scale_0\n\
         property float scale_1\nproperty float scale_2\n",
    );
    for p in props {
        head.push_str(&format!("property float {p}\n"));
    }
    head.push_str("end_header\n");
    let mut out = head.into_bytes();
    for k in 0..(10 + props.len()) {
        out.extend_from_slice(&(k as f32).to_le_bytes());
    }
    out
}

#[test]
fn missing_rot_2_defaults_to_zero() {
    let g = parse_ply(&ply(&["rot_0", "rot_1", "rot_3"]));
    let g = g.expect("缺 rot_2 应兼容");
    assert_eq!(g[0].rot_xyzw[2], 0.0);
    assert!(g[0].rot_xyzw[3] != 0.0);
}

#[test]
fn missing_both_optional_rots_default_to_zero() {
    let g = parse_ply(&ply(&["rot_0", "rot_1"]));
    let g = g.expect("缺 rot_2/rot_3 应兼容");
    assert_eq!(g[0].rot_xyzw[2], 0.0);
    assert_eq!(g[0].rot_xyzw[3], 0.0);
}
