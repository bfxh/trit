//! OCC1 反序列化回归：维度溢出 / 零维 / 超上限必须在分配前返回 Err。

use std::path::PathBuf;

use trit_parts::occ::Mlp;

fn file(tag: &str, text: &str) -> PathBuf {
    let p = std::env::temp_dir().join(format!("trit-occ-{tag}-{}.occ", std::process::id()));
    std::fs::write(&p, text).unwrap();
    p
}

#[test]
fn weight_product_overflow_is_rejected() {
    let p = file(
        "overflow",
        "OCC1 9223372036854775808 4\n\n0 0 0 0\n0 0 0 0\n0\n",
    );
    let err = Mlp::load(&p).err().expect("2^63×4 必须被拒");
    assert!(err.contains("溢出"), "{err}");
}

#[test]
fn zero_input_dim_is_rejected() {
    let p = file("zero-nin", "OCC1 0 4\n");
    let err = Mlp::load(&p).err().expect("nin=0 必须被拒");
    assert!(err.contains("不能为 0"), "{err}");
}

#[test]
fn weight_product_over_cap_is_rejected() {
    let p = file("over-cap", "OCC1 524288 4\n");
    let err = Mlp::load(&p).err().expect("2^19×4 必须超过上限");
    assert!(err.contains("超过上限"), "{err}");
}

#[test]
fn valid_model_still_loads() {
    let m = Mlp::new(6, 4, 2).unwrap();
    let p = file("roundtrip", "");
    m.save(&p).unwrap();
    let back = Mlp::load(&p).unwrap();
    assert_eq!((back.nin, back.nhid), (6, 4));
}
