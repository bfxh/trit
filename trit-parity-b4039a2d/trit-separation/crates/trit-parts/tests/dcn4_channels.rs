//! DCN4 通道/膨胀/输入构成上限回归。

use std::path::PathBuf;

use trit_parts::depthnet::DepthNet;

fn tmp(name: &str) -> PathBuf {
    std::env::temp_dir().join(format!("trit-dcn4-{}-{name}", std::process::id()))
}

fn write(name: &str, body: &str) -> PathBuf {
    let p = tmp(name);
    std::fs::write(&p, body).expect("写临时 DCN");
    p
}

#[test]
fn huge_cin_is_rejected_before_allocation() {
    let p = write("huge-cin", "DCN4 0 0 1 0 1 0 0\n18446744073709551615 1\n");
    assert!(DepthNet::load(&p).is_err());
    let _ = std::fs::remove_file(p);
}

#[test]
fn huge_dil_and_pyr_are_rejected() {
    for body in ["DCN4 0 0 1 0 65 0 0\n", "DCN4 0 0 1 0 1 100000 0\n"] {
        let p = write("bad-head", body);
        assert!(DepthNet::load(&p).is_err(), "{body:?}");
        let _ = std::fs::remove_file(p);
    }
}

#[test]
fn valid_roundtrip_still_loads() {
    let net = DepthNet::new(4, 1);
    let p = tmp("valid.dcn");
    net.save(&p).expect("写合法 DCN");
    let back = DepthNet::load(&p).expect("合法 DCN 应可加载");
    assert_eq!(back.c1.cin, 3);
    assert_eq!(back.c1.cout, 4);
    let _ = std::fs::remove_file(p);
}
