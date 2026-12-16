//! 锁的「年龄」不参与判定：mtime 既不能让活锁被抢走，也不需要回收步骤。
//!
//! 旧实现用 `create_new` + mtime 陈旧阈值（600 s）判持有者死活，持有者只要活过
//! 阈值就被删锁，两个写者能同时读-改-写同一工件。现在锁跟着句柄走，这两条是回归。

mod common;

use common::{age, fixture, hold, patch_run, temp_dir};
use std::fs::OpenOptions;
use std::io::Write;

/// 没有持有者的旧锁直接可用——不再需要「按 mtime 抢锁」这个回收步骤。
#[test]
fn aged_lock_without_holder_is_acquirable() {
    let dir = temp_dir("aged-free");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let lock = dir.join("edited.wsp.lock");
    {
        let mut stale = OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .open(&lock)
            .expect("create stale lock");
        stale
            .write_all(b"pid=4244\nunix_ms=0\n")
            .expect("stale diag");
        age(&stale, 1200);
    }
    let output = patch_run(&source, &patch, &out, None, "100");
    assert!(
        output.status.success(),
        "stderr: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    assert!(out.exists());
}

/// 回归：活锁的 mtime 推过旧阈值（600 s）也不能被抢走，且不能写出工件。
#[test]
fn live_lock_is_not_stolen_by_age() {
    let dir = temp_dir("aged-held");
    let (source, patch) = fixture(&dir);
    let out = dir.join("edited.wsp");
    let holder = hold(&dir.join("edited.wsp.lock"), 4245);
    age(&holder, 1200);
    // 等待比旧阈值短得多；抢锁的诱惑完全来自年龄而不是超时。
    let output = patch_run(&source, &patch, &out, None, "200");
    assert!(
        !output.status.success(),
        "活锁必须挡住写入，实际成功：{}",
        String::from_utf8_lossy(&output.stdout)
    );
    assert!(!out.exists(), "被判陈旧就再也拦不住并发读-改-写");
    drop(holder);
}
