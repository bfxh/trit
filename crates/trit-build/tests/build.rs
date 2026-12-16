//! `trit build` 集成测试：产物、增量缓存、产物校验。

use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn trit_bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-{}-{}-{}",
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

fn run_raw(args: &[&str]) -> (String, String, i32) {
    let out = Command::new(trit_bin())
        .args(args)
        .output()
        .expect("运行 trit");
    (
        String::from_utf8_lossy(&out.stdout).into_owned(),
        String::from_utf8_lossy(&out.stderr).into_owned(),
        out.status.code().unwrap_or(-1),
    )
}

/// 除显式测试默认/compact/decode/cache 的用例外，其余用例都要求 full 产物。
fn run(args: &[&str]) -> (String, String, i32) {
    let needs_full = !args
        .iter()
        .any(|arg| matches!(*arg, "--compact" | "--full" | "--decode" | "--cache"));
    if needs_full {
        let mut full = args.to_vec();
        full.push("--full");
        run_raw(&full)
    } else {
        run_raw(args)
    }
}

#[path = "build/cache_prune.rs"]
mod cache_prune;
#[path = "build/cache_restore.rs"]
mod cache_restore;
#[path = "build/cache_stats.rs"]
mod cache_stats;
#[path = "build/lean.rs"]
mod lean;
