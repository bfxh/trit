//! 写锁测试共享的夹具：`tests/lock.rs`（互斥与释放）和 `tests/lock_age.rs`（年龄）
//! 各自用到不同子集，所以 helper 放在 `tests/common/` 里以 `mod common;` 包含。
//!
//! 老测试各自带一份 helper；`tests/` 根目录下的 `.rs` 会被 cargo 当成独立测试目标，
//! 所以共享代码必须放子目录，不能作为顶层文件。

#![allow(dead_code)]

use std::fs::{self, File, FileTimes, OpenOptions};
use std::io::{Seek, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::time::{Duration, SystemTime};

use trit_wspace::{Layer, Net, to_wsp};

pub fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-lock-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    dir
}

fn sample() -> Net {
    Net::new(vec![
        Layer::new(2, 3, &[1, 0, -1, 0, 1, -1], &[1, -1]).expect("layer"),
    ])
    .expect("net")
}

/// 一份可 `patch` 的 wsp1 + 一个 tile 补丁；返回 `(model.wsp, tile.json)`。
pub fn fixture(dir: &Path) -> (PathBuf, PathBuf) {
    let source = dir.join("model.wsp");
    let patch = dir.join("tile.json");
    fs::write(&source, to_wsp(&sample())).expect("wsp1");
    fs::write(
        &patch,
        r#"{"version":1,"edits":[{"op":"fill_tile","layer":0,"row_start":0,"rows":1,"col_start":0,"cols":1,"to":"+"}]}"#,
    )
    .expect("patch");
    (source, patch)
}

/// 五个用例的参数形状一样，只差 `--log` 有没有给。
pub fn patch_run(
    source: &Path,
    patch: &Path,
    out: &Path,
    log: Option<&Path>,
    wait_ms: &str,
) -> Output {
    let mut args: Vec<String> = vec![
        "patch".to_string(),
        source.to_str().expect("source").to_string(),
        "--patch".to_string(),
        patch.to_str().expect("patch").to_string(),
        "--out".to_string(),
        out.to_str().expect("out").to_string(),
    ];
    if let Some(log) = log {
        args.push("--log".to_string());
        args.push(log.to_str().expect("log").to_string());
    }
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(&args)
        .env("TRIT_LOCK_WAIT_MS", wait_ms)
        .output()
        .expect("run cli")
}

/// 在进程外真实持有 `<target>.lock` 的 OS 锁，并留下 pid 诊断行。
/// 返回的句柄活着 = 锁活着；drop 即释放，和另一个进程持锁等价。
pub fn hold(lock: &Path, pid: u32) -> File {
    let mut file = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(lock)
        .expect("open lock");
    file.try_lock().expect("hold os lock");
    // 诊断必须用同一个句柄写：换句柄的 WriteFile 会被自己刚拿到的排他锁挡住。
    file.rewind().expect("rewind");
    file.write_all(format!("pid={pid}\nunix_ms=0\n").as_bytes())
        .expect("holder diag");
    file.flush().expect("flush diag");
    file
}

/// 把句柄对应文件的 mtime 推到过去；锁的判定不应因此改变。
pub fn age(file: &File, secs: u64) {
    file.set_times(FileTimes::new().set_modified(SystemTime::now() - Duration::from_secs(secs)))
        .expect("mtime");
}
