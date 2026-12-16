//! `--manifest` 并行构建也要遵守 `--no-csv`，不能按任务偷偷写回 CSV。

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use serde_json::Value;

fn bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-manifest-lean-{}-{}-{}",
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
    let output = Command::new(bin())
        .args(args)
        .output()
        .expect("运行 trit-build");
    (
        String::from_utf8_lossy(&output.stdout).into_owned(),
        String::from_utf8_lossy(&output.stderr).into_owned(),
        output.status.code().unwrap_or(-1),
    )
}

fn write_manifest(dir: &Path) -> PathBuf {
    for (name, expr) in [("a", "x & y"), ("b", "x | !y")] {
        fs::write(dir.join(format!("{name}.tri")), format!("{expr}\n")).expect("写 .tri");
    }
    let manifest = dir.join("jobs.json");
    fs::write(
        &manifest,
        r#"{"jobs":[
            {"name":"a","kind":"ternary","source":"a.tri"},
            {"name":"b","kind":"ternary","source":"b.tri"}
        ]}"#,
    )
    .expect("写清单");
    manifest
}

fn build(manifest: &Path, out: &Path, no_csv: bool) -> Value {
    let mut args = vec![
        "--manifest",
        manifest.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--jobs",
        "2",
    ];
    if no_csv {
        args.push("--no-csv");
    }
    let (stdout, stderr, code) = run(&args);
    assert_eq!(code, 0, "stdout={stdout}\nstderr={stderr}");
    let value: Value = serde_json::from_str(&stdout).expect("JSON 输出");
    assert_eq!(value["failed"], 0, "{value}");
    value
}

#[test]
fn manifest_no_csv_applies_to_every_job() {
    let dir = scratch("run");
    let manifest = write_manifest(&dir);
    let lean = dir.join("lean");
    let full = dir.join("full");

    build(&manifest, &lean, true);
    for name in ["a", "b"] {
        let out = lean.join(name);
        assert!(!out.join("truth.csv").exists(), "{name} 不应写 CSV");
        assert!(out.join("truth.tritbin").exists(), "{name} 缺 tritbin");
        let manifest: Value = serde_json::from_str(
            &fs::read_to_string(out.join("build.json")).expect("读 build.json"),
        )
        .expect("build.json 是 JSON");
        assert_eq!(manifest["options"]["csv"], false, "{manifest}");
    }

    build(&manifest, &full, false);
    for name in ["a", "b"] {
        assert!(
            full.join(name).join("truth.csv").exists(),
            "{name} 默认模式必须保留 CSV"
        );
    }
    let _ = fs::remove_dir_all(&dir);
}
