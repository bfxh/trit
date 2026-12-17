//! `--verify-c` 的驱动写盘必须经 fsguard：硬链接目标不被写穿。

use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-verify-hl-{name}-{}-{}",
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

#[test]
fn verify_c_rejects_hardlinked_driver_target() {
    let dir = scratch("driver");
    fs::write(dir.join("v.tri"), "(a & b) | (a & c)\n").expect("写源文件");
    let out = dir.join("v-out");
    fs::create_dir_all(&out).unwrap();
    let victim = dir.join("victim.txt");
    fs::write(&victim, b"ORIGINAL").expect("写 victim");
    fs::hard_link(&victim, out.join("direct_check.c")).expect("建硬链接");

    let output = Command::new(env!("CARGO_BIN_EXE_trit-build"))
        .current_dir(&dir)
        .args(["v.tri", "--out", "v-out", "--verify-c"])
        .output()
        .expect("运行 trit-build");
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert_ne!(output.status.code(), Some(0), "{stderr}");
    assert!(stderr.contains("硬链接"), "{stderr}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(&dir);
}
