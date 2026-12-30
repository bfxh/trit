//! `weights.json` 的 `shape` 括号倒置：40 B 索引必须被拒绝，而不是 slice panic。

use trit_parts::weights::Tensors;

#[test]
fn reversed_shape_brackets_are_rejected() {
    let d = std::env::temp_dir().join(format!("trit-wts-shape-{}", std::process::id()));
    std::fs::create_dir_all(&d).unwrap();
    let json = r#"{"name":"w","off":0,"n":0,"shape":] [0]}"#;
    assert_eq!(json.len(), 40);
    std::fs::write(d.join("weights.json"), json).unwrap();
    std::fs::write(d.join("weights.bin"), b"").unwrap();
    let r = Tensors::load(&d);
    let _ = std::fs::remove_dir_all(&d);
    let e = match r {
        Ok(_) => panic!("倒置 shape 必须被拒"),
        Err(e) => e,
    };
    assert!(e.contains("] 在 [ 之前"), "{e}");
}
