//! TPM1 `cout` 上界：40 B 模型在 `take_f` 分配前必须被拒，不能申请 `4×cout` 字节。

use trit_parts::tpm::TpmModel;

#[test]
fn huge_cout_is_rejected_before_take_f() {
    let dir = std::env::temp_dir().join(format!("trit-tpm-cout-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("huge-cout.tpm");
    let mut b = Vec::new();
    b.extend_from_slice(b"TPM1\0\0\0\0");
    b.extend_from_slice(&1u32.to_le_bytes());
    b.extend_from_slice(&1u32.to_le_bytes());
    for v in [1u32, u32::MAX, 0, 1, 0, 0] {
        b.extend_from_slice(&v.to_le_bytes());
    }
    assert_eq!(b.len(), 40);
    std::fs::write(&path, &b).unwrap();
    let err = match TpmModel::load(&path) {
        Ok(_) => panic!("cout=u32::MAX 必须被拒"),
        Err(e) => e,
    };
    assert!(err.contains("cout="), "{err}");
}
