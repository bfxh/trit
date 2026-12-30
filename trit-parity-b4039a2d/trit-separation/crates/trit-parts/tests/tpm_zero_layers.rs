//! TPM1 层数下界：16 B 的 `n=0` 部署包必须在加载期拒绝，不能把空模型交给 `RefCpu`。

use trit_parts::tpm::TpmModel;

#[test]
fn zero_layers_is_rejected() {
    let dir = std::env::temp_dir().join(format!("trit-tpm-zero-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("zero-layers.tpm");
    let mut b = Vec::new();
    b.extend_from_slice(b"TPM1\0\0\0\0");
    b.extend_from_slice(&1u32.to_le_bytes());
    b.extend_from_slice(&0u32.to_le_bytes());
    assert_eq!(b.len(), 16);
    std::fs::write(&path, &b).unwrap();
    let err = match TpmModel::load(&path) {
        Ok(_) => panic!("0 层模型必须被拒"),
        Err(e) => e,
    };
    assert!(err.contains("层数为 0"), "{err}");
}
