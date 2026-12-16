//! 精简产物只少 CSV：其余产物必须与默认构建逐字节一致。

use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

fn scratch() -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-lean-exact-{}-{}",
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

#[test]
fn lean_outputs_match_full_build() {
    let dir = scratch();
    let source = dir.join("demo.tri");
    fs::write(&source, "(((a & b) | (c & d)) & ((e | f) ^ (g & h)))\n").expect("写源文件");
    let lean = dir.join("lean");
    let full = dir.join("full");
    let src = source.to_str().unwrap();

    let (_, stderr, code) = run(&[
        src,
        "--out",
        lean.to_str().unwrap(),
        "--backend",
        "direct",
        "--no-csv",
    ]);
    assert_eq!(code, 0, "{stderr}");

    let (_, stderr, code) = run(&[src, "--out", full.to_str().unwrap(), "--backend", "direct"]);
    assert_eq!(code, 0, "{stderr}");

    assert!(!lean.join("truth.csv").exists(), "精简模式不应写 CSV");
    assert!(full.join("truth.csv").exists(), "默认模式必须写 CSV");
    for name in ["expr.txt", "truth.tritbin", "direct.c"] {
        assert_eq!(
            fs::read(lean.join(name)).unwrap(),
            fs::read(full.join(name)).unwrap(),
            "{name} 必须与默认构建逐字节相同"
        );
    }
    let _ = fs::remove_dir_all(&dir);
}
