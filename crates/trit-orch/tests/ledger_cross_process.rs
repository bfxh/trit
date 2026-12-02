//! 跨进程并发保存：两个进程同时写同一台账，结果必须是某一方的完整写入。

use std::process::{Command, Stdio};

use trit_orch::LedgerStore;

#[path = "ledger_cross_process/support.rs"]
mod support;
use support::{ledger_lock_released, ledger_with, temp_path};

const CHILD_ENV: &str = "TRIT_LEDGER_CHILD_PATH";

/// 子进程侧：只做保存。父进程运行时没有该环境变量，直接返回。
#[test]
fn child_save() {
    let Ok(path) = std::env::var(CHILD_ENV) else {
        return;
    };
    let store = LedgerStore::new(path);
    for _ in 0..50 {
        store.save(&ledger_with("child", 20)).unwrap();
    }
}

#[test]
fn cross_process_saves_do_not_corrupt_the_ledger() {
    let path = temp_path("shared");
    let child = Command::new(std::env::current_exe().expect("current exe"))
        .args(["--exact", "child_save"])
        .env(CHILD_ENV, &path)
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .expect("spawn child");

    let store = LedgerStore::new(&path);
    for _ in 0..50 {
        store.save(&ledger_with("parent", 20)).unwrap();
    }

    let status = child.wait_with_output().expect("wait child");
    assert!(status.status.success(), "子进程保存失败");

    let loaded = store.load().expect("load 必须成功");
    let has_parent = loaded.attempt("parent-0").is_some();
    let has_child = loaded.attempt("child-0").is_some();
    assert!(
        has_parent ^ has_child,
        "台账必须是某一方的完整写入，不能混合"
    );
    // 释放判据是「别人能再拿到独占锁」，不是「`.lock` 路径消失」；见夹具注释。
    assert!(ledger_lock_released(&path), "两个写者退出后锁必须已释放");

    for suffix in ["", ".bak", ".ledger.lock"] {
        let _ = std::fs::remove_file(format!("{}{}", path.display(), suffix));
    }
}
