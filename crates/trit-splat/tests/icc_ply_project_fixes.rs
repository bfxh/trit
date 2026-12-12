//! 回归测试：ICC parametricCurveType 标签、CRLF PLY 头、NaN/负焦距投影防护。

use trit_splat::camera::Intrinsics;
use trit_splat::color::{ColorSpace, Gamut, icc_profile};
use trit_splat::math::Mat4;
use trit_splat::ply::{RawGaussian, parse_ply};
use trit_splat::splat::project;

#[test]
fn patched_icc_uses_parametric_curve_type_zero() {
    for (gamut, transfer, expected_fixed) in [
        (
            Gamut::Srgb,
            ColorSpace::Bt1886,
            (2.4f32 * 65_536.0).round() as u32,
        ),
        (Gamut::DisplayP3, ColorSpace::Raw, 65_536u32),
        (Gamut::Rec2020, ColorSpace::Raw, 65_536u32),
    ] {
        let p = icc_profile(gamut, transfer).expect("应生成 ICC");
        let count = u32::from_be_bytes(p[128..132].try_into().unwrap()) as usize;
        let mut checked = 0;
        for i in 0..count {
            let entry = 132 + i * 12;
            let sig = &p[entry..entry + 4];
            if sig == b"rTRC" || sig == b"gTRC" || sig == b"bTRC" {
                let off = u32::from_be_bytes(p[entry + 4..entry + 8].try_into().unwrap()) as usize;
                let size =
                    u32::from_be_bytes(p[entry + 8..entry + 12].try_into().unwrap()) as usize;
                assert_eq!(size, 16);
                assert_eq!(&p[off..off + 4], b"para");
                assert_eq!(&p[off + 4..off + 12], &[0u8; 8]);
                assert_eq!(
                    u32::from_be_bytes(p[off + 12..off + 16].try_into().unwrap()),
                    expected_fixed
                );
                checked += 1;
            }
        }
        assert_eq!(checked, 3);
    }
}

#[test]
fn parse_ply_accepts_crlf_end_header() {
    let header = concat!(
        "ply\r\n",
        "format binary_little_endian 1.0\r\n",
        "element vertex 1\r\n",
        "property float x\r\n",
        "property float y\r\n",
        "property float z\r\n",
        "property float f_dc_0\r\n",
        "property float f_dc_1\r\n",
        "property float f_dc_2\r\n",
        "property float opacity\r\n",
        "property float scale_0\r\n",
        "property float scale_1\r\n",
        "property float scale_2\r\n",
        "property float rot_0\r\n",
        "property float rot_1\r\n",
        "property float rot_2\r\n",
        "property float rot_3\r\n",
        "end_header\r\n"
    );
    let mut bytes = header.as_bytes().to_vec();
    let floats: [f32; 14] = [
        1.25, -2.5, 3.75, 0.1, 0.2, 0.3, 0.0, -1.0, -1.0, -1.0, 1.0, 0.0, 0.0, 0.0,
    ];
    for v in floats {
        bytes.extend_from_slice(&v.to_le_bytes());
    }
    let gs = parse_ply(&bytes).expect("CRLF PLY 合法");
    assert_eq!(gs.len(), 1);
    assert_eq!(gs[0].position, [1.25, -2.5, 3.75]);
}

#[test]
fn project_rejects_nan_and_non_positive_focal_length() {
    let base = RawGaussian {
        position: [0.0, 0.0, -2.0],
        f_dc: [0.0; 3],
        f_rest: Vec::new(),
        opacity_logit: 2.0,
        scale_log: [-2.0; 3],
        rot_xyzw: [0.0, 0.0, 0.0, 1.0],
    };
    let ok_intr = Intrinsics {
        width: 64,
        height: 64,
        fl_x: 50.0,
        fl_y: 50.0,
        cx: 32.0,
        cy: 32.0,
    };
    assert!(project(&base, &Mat4::identity(), &ok_intr, None).is_some());

    let mut nan_g = base.clone();
    nan_g.position[2] = f32::NAN;
    assert!(project(&nan_g, &Mat4::identity(), &ok_intr, None).is_none());

    let bad_intr = Intrinsics {
        fl_x: -50.0,
        ..ok_intr
    };
    assert!(project(&base, &Mat4::identity(), &bad_intr, None).is_none());
}
