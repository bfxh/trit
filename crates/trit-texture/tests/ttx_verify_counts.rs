//! `ttx-verify` 的计数必须来自实际 PNG 语料，并拒绝重名索引（#1001）。
//!
//! 回归两个方向：`ttx-pack` 正常产出的单图包必须 PASS；把同一索引行复制两次、
//! 再把清单 `data.files/bytes` 抬到索引合计的伪造包必须 FAIL。

#![cfg(feature = "png")]

use std::fs;
use std::process::Command;

use trit_core::fingerprint::sha256_hex;
use trit_texture::convert::RgbaImage;
use trit_texture::pngio::save_png_rgba;

fn run(bin: &str, args: &[&str]) -> std::process::Output {
    Command::new(bin).args(args).output().unwrap()
}

#[test]
fn normal_pack_passes_and_duplicate_index_counts_do_not() {
    let dir = std::env::temp_dir().join(format!("trit-ttx-verify-counts-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let data = dir.join("data");
    let pack = dir.join("pack");
    fs::create_dir_all(&data).unwrap();

    let image = RgbaImage {
        width: 8,
        height: 8,
        rgba: (0..8 * 8 * 4).map(|i| (i % 251) as u8).collect(),
    };
    let png_path = data.join("one.png");
    save_png_rgba(&png_path, &image).unwrap();
    let png_bytes = fs::metadata(&png_path).unwrap().len();

    let out = run(
        env!("CARGO_BIN_EXE_ttx-pack"),
        &[
            "--data",
            data.to_str().unwrap(),
            "--out",
            pack.to_str().unwrap(),
        ],
    );
    assert!(
        out.status.success(),
        "ttx-pack failed: {}",
        String::from_utf8_lossy(&out.stderr)
    );

    let out = run(
        env!("CARGO_BIN_EXE_ttx-verify"),
        &["--pack", pack.to_str().unwrap()],
    );
    assert!(
        out.status.success(),
        "normal pack must PASS: {}",
        String::from_utf8_lossy(&out.stdout)
    );

    let index_text = fs::read_to_string(pack.join("pack.index.tsv")).unwrap();
    let mut lines = index_text.lines();
    let header = lines.next().unwrap();
    let row = lines.next().unwrap();
    let ttx_bytes: u64 = row.split('\t').nth(1).unwrap().parse().unwrap();
    let bad_index = format!("{header}\n{row}\n{row}\n");
    let old_sha = sha256_hex(index_text.as_bytes());
    let new_sha = sha256_hex(bad_index.as_bytes());

    let manifest_path = pack.join("pack.manifest.json");
    let manifest = fs::read_to_string(&manifest_path).unwrap();
    let old_counts = format!("\"files\": 1, \"bytes\": {png_bytes}");
    let new_counts = format!("\"files\": 2, \"bytes\": {}", ttx_bytes * 2);
    assert!(manifest.contains(&old_counts));
    let manifest = manifest
        .replace(&old_counts, &new_counts)
        .replace(&old_sha, &new_sha);
    fs::write(pack.join("pack.index.tsv"), bad_index).unwrap();
    fs::write(&manifest_path, manifest).unwrap();

    let out = run(
        env!("CARGO_BIN_EXE_ttx-verify"),
        &["--pack", pack.to_str().unwrap()],
    );
    assert!(
        !out.status.success(),
        "duplicate index must FAIL: {}",
        String::from_utf8_lossy(&out.stdout)
    );
    assert!(!pack.join("pack.verify.json").exists());
    assert!(pack.join("pack.verify.reject.json").exists());

    let _ = fs::remove_dir_all(&dir);
}
