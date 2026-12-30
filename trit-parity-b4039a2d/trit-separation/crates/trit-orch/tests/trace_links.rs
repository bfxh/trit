//! 轨迹存储硬链接反向证明：shadow / event store / 锁路径拒绝链接目标，正常路径可写。
use std::collections::BTreeMap;
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use trit_orch::{
    Ledger, Limits, Resources, Snapshot, TraceEvent, TraceEventKind, TraceEventStore, TraceStep,
    TraceStore,
};

fn temp_root(tag: &str) -> PathBuf {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let root = std::env::temp_dir().join(format!(
        "trit-trace-link-{tag}-{}-{nanos}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    root
}

fn trace_step() -> TraceStep {
    TraceStep {
        revision: 1,
        tasks: Vec::new(),
        snapshot: Snapshot {
            revision: 1,
            observations: BTreeMap::new(),
        },
        limits: Limits {
            workers: 1,
            capacity: Resources::new(1, 1),
            tokens: 10,
        },
        ledger: Ledger::new(),
    }
}

#[test]
fn shadow_trace_append_rejects_hardlink_and_keeps_regular_path() {
    let root = temp_root("shadow-trace");
    let victim = root.join("victim.txt");
    fs::write(&victim, b"ORIGINAL").unwrap();
    let path = root.join("trace.jsonl");
    fs::hard_link(&victim, &path).unwrap();

    assert!(TraceStore::new(&path).append(&trace_step()).is_err());
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");

    fs::remove_file(&path).unwrap();
    let store = TraceStore::new(&path);
    store.append(&trace_step()).unwrap();
    assert_eq!(store.load().unwrap().len(), 1);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn trace_event_store_rejects_hardlink_target_and_hardlink_lock() {
    let root = temp_root("event-trace");
    let victim = root.join("victim.txt");
    fs::write(&victim, b"ORIGINAL").unwrap();
    let log = root.join("events.jsonl");
    let lock = root.join("events.jsonl.lock");
    fs::hard_link(&victim, &lock).unwrap();
    let store = TraceEventStore::new(&log);
    let event = TraceEvent::new("t", 1, TraceEventKind::PlanPatched, "c", 11);
    assert!(store.append(&event).is_err(), "硬链接锁文件必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_file(&lock).unwrap();

    fs::hard_link(&victim, &log).unwrap();
    assert!(store.append(&event).is_err(), "硬链接轨迹目标必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_file(&log).unwrap();

    store.append(&event).unwrap();
    assert_eq!(store.load().unwrap().len(), 1);
    let _ = fs::remove_dir_all(&root);
}
