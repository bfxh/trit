//! 跑 `trit` 二进制的小工具：路径先从 `CARGO_BIN_EXE_trit` 取，取不到就按 target 目录推。

use std::path::PathBuf;
use std::process::Command;

pub fn trit() -> PathBuf {
    if let Ok(path) = std::env::var("CARGO_BIN_EXE_trit") {
        return PathBuf::from(path);
    }
    let mut dir = std::env::current_exe().expect("current exe");
    dir.pop();
    if dir.ends_with("deps") {
        dir.pop();
    }
    dir.join(format!("trit{}", std::env::consts::EXE_SUFFIX))
}

pub fn run(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(trit())
        .args(args)
        .output()
        .expect("failed to run trit binary");
    let stdout = String::from_utf8_lossy(&output.stdout).to_string();
    let stderr = String::from_utf8_lossy(&output.stderr).to_string();
    (stdout, stderr, output.status.code().unwrap_or(-1))
}
