//! `--no-csv` 精简产物回归：省略 CSV，但精确值与校验链路不变。

use std::fs;
use std::path::PathBuf;
use std::process::Command;

use serde_json::Value;

fn trit_bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-lean-{}-{}-{}",
        name,
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|duration| duration.as_nanos())
            .unwrap_or(0)
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("创建临时目录");
    dir
}

fn run(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(trit_bin())
        .args(args)
        .output()
        .expect("运行 trit-build");
    (
        String::from_utf8_lossy(&output.stdout).into_owned(),
        String::from_utf8_lossy(&output.stderr).into_owned(),
        output.status.code().unwrap_or(-1),
    )
}

fn dir_bytes(dir: &std::path::Path) -> u64 {
    fs::read_dir(dir)
        .expect("读产物目录")
        .filter_map(|entry| entry.ok())
        .filter(|entry| entry.file_type().is_ok_and(|kind| kind.is_file()))
        .filter_map(|entry| entry.metadata().ok())
        .map(|metadata| metadata.len())
        .sum()
}

#[test]
fn no_csv_keeps_exact_tritbin_and_check_cache() {
    let dir = scratch("basic");
    let source = dir.join("demo.tri");
    fs::write(&source, "(a & b) | (c & d) | (e & f) | (g & h)\n").expect("写源文件");
    let lean = dir.join("lean");
    let full = dir.join("full");
    let src = source.to_str().unwrap();

    let (stdout, stderr, code) = run(&[
        src,
        "--out",
        lean.to_str().unwrap(),
        "--backend",
        "direct",
        "--no-csv",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(!lean.join("truth.csv").exists(), "精简模式不应写 CSV");
    assert!(lean.join("truth.tritbin").exists(), "精确值必须保留");
    let manifest: Value = serde_json::from_str(&stdout).expect("构建摘要不是 JSON");
    assert_eq!(manifest["options"]["csv"], false);
    assert!(
        !manifest["outputs"]
            .as_object()
            .unwrap()
            .contains_key("truth.csv")
    );

    let (checked, stderr, code) = run(&[
        src,
        "--out",
        lean.to_str().unwrap(),
        "--backend",
        "direct",
        "--no-csv",
        "--check",
    ]);
    assert_eq!(code, 0, "{checked} {stderr}");
    assert!(checked.contains("\"ok\":true"), "{checked}");

    let (cached, _, code) = run(&[
        src,
        "--out",
        lean.to_str().unwrap(),
        "--backend",
        "direct",
        "--no-csv",
    ]);
    assert_eq!(code, 0);
    assert!(cached.contains("\"cached\":true"), "{cached}");

    let (_, stderr, code) = run(&[src, "--out", full.to_str().unwrap(), "--backend", "direct"]);
    assert_eq!(code, 0, "{stderr}");
    assert!(full.join("truth.csv").exists(), "默认模式必须保留 CSV");
    assert!(
        dir_bytes(&lean) < dir_bytes(&full),
        "精简目录应小于默认目录：lean={} full={}",
        dir_bytes(&lean),
        dir_bytes(&full)
    );

    let _ = fs::remove_dir_all(&dir);
}
