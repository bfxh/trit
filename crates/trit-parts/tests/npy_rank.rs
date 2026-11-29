//! `.npy` 形状秩回归：i32 必须二维；非法维度 token 不能静默丢弃；f32 仍支持 3 维法线。

use trit_parts::npy::{read_f32, read_i32};

fn npy(hdr: &str, data: &[u8], tag: &str) -> std::path::PathBuf {
    let mut b = b"\x93NUMPY\x01\x00".to_vec();
    b.extend_from_slice(&(hdr.len() as u16).to_le_bytes());
    b.extend_from_slice(hdr.as_bytes());
    b.extend_from_slice(data);
    let p = std::env::temp_dir().join(format!("trit-npy-{tag}-{}.npy", std::process::id()));
    std::fs::write(&p, &b).unwrap();
    p
}

#[test]
fn rank_one_i32_is_rejected() {
    let data: Vec<u8> = [1i32, 2]
        .into_iter()
        .flat_map(|v| v.to_le_bytes())
        .collect();
    let p = npy(
        "{'descr': '<i4', 'fortran_order': False, 'shape': (2,), }\n",
        &data,
        "rank1",
    );
    let err = read_i32(&p).expect_err("1 维 seg 必须被拒");
    assert!(err.contains("2 维"), "{err}");
}
#[test]
fn malformed_dimension_token_is_rejected() {
    let data: Vec<u8> = [1i32, 2, 3, 4]
        .into_iter()
        .flat_map(|v| v.to_le_bytes())
        .collect();
    let p = npy(
        "{'descr': '<i4', 'fortran_order': False, 'shape': (2, foo), }\n",
        &data,
        "badshape",
    );
    let err = read_i32(&p).expect_err("非法维度必须被拒");
    assert!(err.contains("非负整数"), "{err}");
}
#[test]
fn three_dimensional_f32_is_still_accepted() {
    let data: Vec<u8> = [1.0f32, 0.0, 0.0]
        .into_iter()
        .flat_map(|v| v.to_le_bytes())
        .collect();
    let p = npy(
        "{'descr': '<f4', 'fortran_order': False, 'shape': (1, 1, 3), }\n",
        &data,
        "normal3d",
    );
    let (values, shape) = read_f32(&p).unwrap();
    assert_eq!(shape, vec![1, 1, 3]);
    assert_eq!(values, vec![1.0, 0.0, 0.0]);
}
