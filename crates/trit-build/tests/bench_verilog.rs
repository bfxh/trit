//! Verilog 真值表压测入口（默认忽略）。
//!
//! ```text
//! cargo test --release -p trit-build --test build_lower -- --ignored --nocapture bench_verilog_table
//! ```

use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-bench-{}-{}-{}",
        name,
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0)
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("创建临时目录");
    dir
}

fn design(inputs: usize, gates: usize) -> String {
    let mut text = format!(
        "module big({}, output y);\n",
        (0..inputs)
            .map(|i| format!("input v{i}"))
            .collect::<Vec<_>>()
            .join(", ")
    );
    let mut last = "v0".to_string();
    for gate in 0..gates {
        let op = ["and", "or", "xor"][(gate / 7) % 3];
        let out = format!("n{gate}");
        let other = format!("v{}", gate % inputs);
        text.push_str(&format!("  {op} g{gate} ({out}, {last}, {other});\n"));
        last = out;
    }
    text.push_str(&format!("  buf gfinal (y, {last});\nendmodule\n"));
    text
}

#[test]
#[ignore = "benchmark，不进默认门禁"]
fn bench_verilog_table() {
    let dir = scratch("table");
    let inputs = 12;
    let gates = 256;
    let source = dir.join("big.v");
    fs::write(&source, design(inputs, gates)).expect("写压测网表");
    let started = std::time::Instant::now();
    let output = Command::new(bin())
        .args([
            source.to_str().unwrap(),
            "--out",
            dir.join("out").to_str().unwrap(),
            "--force",
            "--no-cache",
        ])
        .output()
        .expect("运行 trit-build");
    let wall = started.elapsed();
    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    let manifest: serde_json::Value = serde_json::from_slice(&output.stdout).unwrap();
    assert_eq!(manifest["options"]["assignments"], 531_441);
    eprintln!("verilog table: {inputs} inputs / {gates} gates = {wall:?}");
    let _ = fs::remove_dir_all(&dir);
}
