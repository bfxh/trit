//! 可选压缩文本产物：`.gz` 解压后必须与未压缩产物逐字节相同。

mod common;

use std::fs;
use std::io::Read;
use std::path::Path;

use common::{out_dir, run_json, scratch, write_source};

fn gunzip(path: &Path) -> Vec<u8> {
    let bytes = fs::read(path).expect("读 gzip 产物");
    assert_eq!(
        &bytes[..2],
        b"\x1f\x8b",
        "不是 gzip 魔数: {}",
        path.display()
    );
    let mut decoder = flate2::read::GzDecoder::new(&bytes[..]);
    let mut out = Vec::new();
    decoder.read_to_end(&mut out).expect("解压 gzip 产物");
    out
}

#[test]
fn compressed_text_decompresses_to_the_raw_bytes() {
    let dir = scratch("compressed-text");
    let source = write_source(&dir, "compressed", "(a & b) | !c\n");
    let raw_out = out_dir(&dir, "raw");
    let gz_out = out_dir(&dir, "gz");

    let (raw, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        raw_out.to_str().unwrap(),
        "--full",
    ]);
    assert_eq!(code, 0, "{stderr}\n{raw}");
    let (gz, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        gz_out.to_str().unwrap(),
        "--full",
        "--compress-text",
    ]);
    assert_eq!(code, 0, "{stderr}\n{gz}");
    assert_eq!(gz["options"]["compressText"], true, "{gz}");

    for raw_name in ["truth.csv", "lookup.c"] {
        let gz_name = format!("{raw_name}.gz");
        assert!(
            gz["outputs"][&gz_name]["hash"].as_str().is_some(),
            "manifest 缺 {gz_name}: {gz}"
        );
        assert!(
            !gz_out.join(raw_name).exists(),
            "压缩模式不应再写未压缩 {raw_name}"
        );
        assert_eq!(
            gunzip(&gz_out.join(&gz_name)),
            fs::read(raw_out.join(raw_name)).unwrap(),
            "{gz_name} 解压后与 {raw_name} 不一致"
        );
    }

    let (check, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        gz_out.to_str().unwrap(),
        "--full",
        "--compress-text",
        "--check",
    ]);
    assert_eq!(code, 0, "{stderr}\n{check}");
    assert_eq!(check["ok"], true, "{check}");
    let _ = fs::remove_dir_all(&dir);
}
#[path = "compressed_text/deterministic.rs"]
mod deterministic;
