//! 跨进程台账测试的夹具：临时路径、台账构造与写锁释放判据。

use std::path::PathBuf;

use trit_orch::Ledger;

pub(super) fn temp_path(tag: &str) -> PathBuf {
    let mut path = std::env::temp_dir();
    path.push(format!(
        "trit-orch-ledger-xproc-{tag}-{}.json",
        std::process::id()
    ));
    let _ = std::fs::remove_file(&path);
    path
}

pub(super) fn ledger_with(prefix: &str, count: u32) -> Ledger {
    let mut ledger = Ledger::new();
    for index in 0..count {
        let name = format!("{prefix}-{index}");
        ledger.prepare(&name, 0, &name, 1).unwrap();
    }
    ledger
}

/// 台账写锁（`<path>.ledger.lock`）是否已释放。判据是「别人能再拿到独占锁」，不是
/// 「`.lock` 路径消失」：Drop 只解锁，空锁文件留在原地当会合点，删它才制造读者空窗。
pub(super) fn ledger_lock_released(data: &std::path::Path) -> bool {
    let mut lock = data.as_os_str().to_os_string();
    lock.push(".ledger.lock");
    let opened = std::fs::OpenOptions::new()
        .read(true)
        .write(true)
        .open(PathBuf::from(lock));
    match opened {
        Ok(file) => file.try_lock().is_ok(),
        Err(_) => false,
    }
}
