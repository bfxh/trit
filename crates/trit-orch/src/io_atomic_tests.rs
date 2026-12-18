use super::*;
use std::fs::OpenOptions;
use std::io::Write as _;
use std::sync::atomic::Ordering;

struct Dir(std::path::PathBuf);

impl Drop for Dir {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

/// 夹具按测试名分目录：二进制内测试是并发线程，只按 pid 分会撞同一个 `ledger.json`，截断窗口里读到空文件。
fn dir(tag: &str) -> Dir {
    let base = std::env::temp_dir();
    let path = base.join(format!("trit-io-atomic-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&path);
    std::fs::create_dir_all(&path).expect("temp dir");
    Dir(path)
}

fn put(path: &Path, body: &[u8]) {
    let mut file = OpenOptions::new()
        .create(true)
        .write(true)
        .truncate(true)
        .open(path)
        .unwrap();
    file.write_all(body).unwrap();
}

#[test]
fn replace_swaps_whole_file_over_existing_target() {
    let dir = dir("swap");
    let dest = dir.0.join("ledger.json");
    let temp = dir.0.join("ledger.json.tmp");
    put(&dest, b"old");
    put(&temp, b"new");
    replace_file(&temp, &dest).expect("目标存在时 rename 就该直接覆盖");

    assert_eq!(std::fs::read(&dest).unwrap(), b"new");
    assert!(!temp.exists(), "换成功后不应留下 tmp");
}

#[test]
fn failed_replace_leaves_target_alone() {
    let dir = dir("fail");
    let dest = dir.0.join("ledger.json");
    put(&dest, b"old");

    let error = replace_file(&dir.0.join("missing.tmp"), &dest);
    assert!(error.is_err());
    assert_eq!(std::fs::read(&dest).unwrap(), b"old");
}

#[test]
fn write_synced_replaces_target_and_cleans_temp() {
    let dir = dir("synced");
    let dest = dir.0.join("trace.jsonl");
    put(&dest, b"old");
    write_synced(&dest, b"new", "轨迹").expect("写入成功");
    assert_eq!(std::fs::read(&dest).unwrap(), b"new");
    let stray: Vec<_> = std::fs::read_dir(&dir.0)
        .unwrap()
        .filter_map(Result::ok)
        .filter(|entry| entry.file_name().to_string_lossy().ends_with(".trit-tmp"))
        .collect();
    assert!(stray.is_empty(), "不应留下临时文件: {stray:?}");
}

#[test]
fn write_synced_ignores_preplaced_link_temp_names() {
    let dir = dir("preplaced");
    let dest = dir.0.join("trace.jsonl");
    let victim = dir.0.join("victim.txt");
    put(&victim, b"ORIGINAL");
    let seq = NEXT_TEMP.load(Ordering::Acquire);
    let preplaced = dir.0.join(format!(
        ".trace.jsonl.{}.{seq}.trit-tmp",
        std::process::id()
    ));
    #[cfg(unix)]
    std::os::unix::fs::symlink(&victim, &preplaced).unwrap();
    #[cfg(not(unix))]
    std::fs::hard_link(&victim, &preplaced).unwrap();
    write_synced(&dest, b"new", "轨迹").expect("应跳到下一个唯一名");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    assert_eq!(std::fs::read(&dest).unwrap(), b"new");
}

fn event(seq: u64) -> crate::TraceEvent {
    crate::TraceEvent::new(
        "trace-a",
        seq,
        crate::TraceEventKind::PlanPatched,
        "corr",
        seq,
    )
}

fn step() -> crate::TraceStep {
    crate::TraceStep {
        revision: 1,
        tasks: Vec::new(),
        snapshot: crate::Snapshot {
            revision: 1,
            observations: std::collections::BTreeMap::new(),
        },
        limits: crate::Limits {
            workers: 1,
            capacity: crate::Resources::new(1, 1),
            tokens: 10,
        },
        ledger: crate::Ledger::new(),
    }
}

#[test]
fn trace_event_store_rejects_symlink_hardlink_and_accepts_regular() {
    let dir = dir("trace-event");
    let path = dir.0.join("trace.jsonl");
    let victim = dir.0.join("victim.txt");
    put(&victim, b"ORIGINAL");
    let store = crate::TraceEventStore::new(&path);
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(&victim, &path).unwrap();
        assert!(store.append(&event(1)).is_err(), "符号链接必须拒绝");
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_file(&path).unwrap();
    }
    std::fs::hard_link(&victim, &path).unwrap();
    assert!(store.append(&event(1)).is_err(), "硬链接必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_file(&path).unwrap();

    store.append(&event(1)).expect("普通路径正向追加");
    assert_eq!(store.load().unwrap().len(), 1);
}

#[test]
fn shadow_store_rejects_symlink_hardlink_and_accepts_regular() {
    let dir = dir("shadow-store");
    let path = dir.0.join("shadow.jsonl");
    let victim = dir.0.join("victim.txt");
    put(&victim, b"ORIGINAL");
    let store = crate::TraceStore::with_anchor(&path, b"key");
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(&victim, &path).unwrap();
        assert!(store.append(&step()).is_err(), "符号链接必须拒绝");
        assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
        std::fs::remove_file(&path).unwrap();
    }
    std::fs::hard_link(&victim, &path).unwrap();
    assert!(store.append(&step()).is_err(), "硬链接必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_file(&path).unwrap();

    store.append(&step()).expect("普通路径正向追加");
    assert_eq!(store.load().unwrap().len(), 1);
}

#[test]
fn recover_tail_rejects_links_and_rewrites_regular_file() {
    let dir = dir("recover");
    let path = dir.0.join("trace.jsonl");
    let victim = dir.0.join("victim.txt");
    put(&victim, b"line1\npartial");
    let store = crate::TraceEventStore::new(&path);
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(&victim, &path).unwrap();
        assert!(
            store.truncate_incomplete_tail().is_err(),
            "符号链接必须拒绝"
        );
        assert_eq!(std::fs::read(&victim).unwrap(), b"line1\npartial");
        std::fs::remove_file(&path).unwrap();
    }
    std::fs::hard_link(&victim, &path).unwrap();
    assert!(store.truncate_incomplete_tail().is_err(), "硬链接必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"line1\npartial");
    std::fs::remove_file(&path).unwrap();

    put(&path, b"line1\npartial");
    assert_eq!(store.truncate_incomplete_tail().unwrap(), 7);
    assert_eq!(std::fs::read(&path).unwrap(), b"line1\n");
}
