//! `ttx-verify` 不得信任索引名越出语料目录，也不得让空包 + 非空索引 PASS。

#![cfg(feature = "png")]

use std::process::Command;

#[test]
fn traversal_index_is_rejected_and_empty_pack_cannot_pass() {
    let dir = std::env::temp_dir().join(format!("trit-ttx-verify-path-{}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    let pack = dir.join("pack");
    let outside = dir.join("outside");
    std::fs::create_dir_all(&pack).unwrap();
    std::fs::create_dir_all(&outside).unwrap();
    std::fs::write(outside.join("secret.png"), b"ORIGINAL").unwrap();

    let index = "../secret.png\t62\t3.875000\tinf\t0\t0000000000000000000000000000000000000000000000000000000000000000\n";
    let index_sha = trit_core::fingerprint::sha256_hex(index.as_bytes());
    let empty = trit_texture::pack::fingerprint_pngs(&[]).unwrap();
    let root = pack.to_string_lossy().replace('\\', "/");
    let manifest = format!(
        "{{\"config\":{{\"version\":\"ttx2\",\"mip\":false,\"limit\":0,\"sample_stride\":5}},\
         \"data\":{{\"files\":0,\"bytes\":0,\"algo\":\"sha256-content-v1\",\
         \"hash\":\"sha256:{}\",\"root\":\"{root}\"}},\
         \"index_sha256\":\"{index_sha}\",\"result\":{{\"psnr_mean\":null}}}}",
        empty.hash
    );
    std::fs::write(pack.join("pack.index.tsv"), index).unwrap();
    std::fs::write(pack.join("pack.manifest.json"), manifest).unwrap();

    let out = Command::new(env!("CARGO_BIN_EXE_ttx-verify"))
        .args(["--pack", pack.to_str().unwrap()])
        .output()
        .unwrap();
    assert!(!out.status.success(), "越界索引不得 PASS");
    assert_eq!(
        std::fs::read_to_string(outside.join("secret.png")).unwrap(),
        "ORIGINAL"
    );
    let _ = std::fs::remove_dir_all(&dir);
}
