//! 追加写盘必须经 fsguard：硬链接目标被拒绝且 victim 不被写穿。

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use trit_orch::{
    Ledger, Limits, Resources, Snapshot, TraceEvent, TraceEventKind, TraceEventStore, TraceStep,
    TraceStore,
};

fn root(tag: &str) -> PathBuf {
    let mut path = std::env::temp_dir();
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    path.push(format!(
        "trit-orch-append-{tag}-{}-{nanos}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&path);
    fs::create_dir_all(&path).unwrap();
    path
}

fn hardlink_victim(root: &Path, target: &Path, body: &[u8]) -> PathBuf {
    let victim = root.join("victim.bin");
    fs::write(&victim, body).unwrap();
    fs::hard_link(&victim, target).unwrap();
    victim
}

fn event(seq: u64) -> TraceEvent {
    TraceEvent::new("t", seq, TraceEventKind::TaskSelected, "c", 100 + seq)
}

fn step() -> TraceStep {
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
fn trace_append_rejects_hardlinked_target() {
    let root = root("trace");
    let path = root.join("trace.jsonl");
    let victim = hardlink_victim(&root, &path, b"");
    let store = TraceEventStore::new(&path);
    let error = store.append(&event(1)).expect_err("硬链接目标必须拒绝");
    assert!(error.to_string().contains("硬链接"), "{error}");
    assert_eq!(fs::read(&victim).unwrap(), b"");
    fs::remove_file(&path).unwrap();
    store.append(&event(1)).unwrap();
    assert_eq!(store.load().unwrap().len(), 1);
    let _ = fs::remove_dir_all(root);
}

#[test]
fn shadow_append_rejects_hardlinked_target() {
    let root = root("shadow");
    let path = root.join("shadow.jsonl");
    let victim = hardlink_victim(&root, &path, b"ORIGINAL");
    let store = TraceStore::with_anchor(&path, b"key");
    let error = store.append(&step()).expect_err("硬链接目标必须拒绝");
    assert!(error.to_string().contains("硬链接"), "{error}");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    fs::remove_file(&path).unwrap();
    store.append(&step()).unwrap();
    assert_eq!(store.load().unwrap().len(), 1);
    let _ = fs::remove_dir_all(root);
}
