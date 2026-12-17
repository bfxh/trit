//! trit-orch 输出写盘必须经 fsguard：硬链接目标不被写穿，且被拒绝。

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

use serde_json::json;
use trit_orch::delivery::{self, DeliveryJournal};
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
        "trit-orch-output-{tag}-{}-{nanos}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&path);
    fs::create_dir_all(&path).unwrap();
    path
}

fn suffix(path: &Path, extra: &str) -> PathBuf {
    let mut name = path.as_os_str().to_os_string();
    name.push(extra);
    PathBuf::from(name)
}

fn hardlink_victim(root: &Path, target: &Path, bytes: &[u8]) -> PathBuf {
    let victim = root.join("victim.bin");
    fs::write(&victim, bytes).unwrap();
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

fn journal_for(root: &Path) -> DeliveryJournal {
    let packet = root.join("packet.json");
    let body = json!({
        "id": "p1",
        "from": "agent-a",
        "to": "agent-b",
        "goal": "hand off the ledger",
        "base_commit": "6143af9e",
        "state_hash": "H",
        "decisions": ["keep it in rust"],
        "open_questions": [],
        "claims": [],
        "evidence": [],
        "next_action": "read the ledger",
        "idempotency_key": "p1-key",
        "expires_at": 10_000_000_000u64,
    });
    fs::write(&packet, serde_json::to_vec_pretty(&body).unwrap()).unwrap();
    delivery::sent(root, &packet, "", 100).unwrap()
}

fn assert_hardlink_error(error: &impl std::fmt::Display, unexpected: &str) -> String {
    let text = error.to_string();
    assert!(text.contains("硬链接"), "{unexpected}: {text}");
    text
}

#[test]
fn delivery_journal_rejects_hardlinked_target() {
    let root = root("delivery-target");
    let journal = journal_for(&root);
    let target = DeliveryJournal::path(&root, "p1");
    fs::remove_file(&target).unwrap();
    let victim = hardlink_victim(&root, &target, b"VICTIM");
    let error = journal.save(&root).expect_err("硬链接目标必须拒绝");
    assert_hardlink_error(&error, "交接账本目标硬链接");
    assert_eq!(fs::read(&victim).unwrap(), b"VICTIM");
    let _ = fs::remove_dir_all(root);
}

#[test]
fn delivery_journal_ignores_legacy_temp_hardlink() {
    let root = root("delivery-temp");
    let journal = journal_for(&root);
    let target = DeliveryJournal::path(&root, "p1");
    fs::remove_file(&target).unwrap();
    let temp = target.with_extension("json.tmp");
    let victim = hardlink_victim(&root, &temp, b"VICTIM");
    journal.save(&root).unwrap();
    assert_eq!(fs::read(&victim).unwrap(), b"VICTIM");
    assert_eq!(DeliveryJournal::load(&root, "p1").unwrap(), journal);
    let _ = fs::remove_dir_all(root);
}

#[test]
fn recover_truncation_rejects_hardlinked_target() {
    let root = root("recover-all");
    let path = root.join("trace.jsonl");
    let victim = hardlink_victim(&root, &path, b"ORIGINAL");
    let error = TraceEventStore::new(&path)
        .truncate_incomplete_tail()
        .expect_err("硬链接目标必须拒绝");
    assert_hardlink_error(&error, "半行恢复");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(root);
}

#[test]
fn recover_trim_rejects_hardlinked_target() {
    let root = root("recover-tail");
    let path = root.join("trace.jsonl");
    let victim = hardlink_victim(&root, &path, b"LINE\nHALF");
    let error = TraceEventStore::new(&path)
        .truncate_incomplete_tail()
        .expect_err("硬链接目标必须拒绝");
    assert_hardlink_error(&error, "尾截断");
    assert_eq!(fs::read(&victim).unwrap(), b"LINE\nHALF");
    let _ = fs::remove_dir_all(root);
}

#[test]
fn trace_watermark_rejects_hardlinked_target() {
    let root = root("watermark");
    let path = root.join("trace.jsonl");
    let watermark = suffix(&path, ".watermark");
    let victim = hardlink_victim(&root, &watermark, b"0\n");
    let error = TraceEventStore::new(&path)
        .append(&event(1))
        .expect_err("水位硬链接目标必须拒绝");
    assert_hardlink_error(&error, "水位");
    assert_eq!(fs::read(&victim).unwrap(), b"0\n");
    let _ = fs::remove_dir_all(root);
}

#[test]
fn trace_anchor_rejects_hardlinked_target() {
    let root = root("trace-anchor");
    let path = root.join("trace.jsonl");
    let anchor = suffix(&path, ".anchor");
    let victim = hardlink_victim(&root, &anchor, b"ORIGINAL");
    let error = TraceEventStore::with_anchor(&path, b"key")
        .append(&event(1))
        .expect_err("锚点硬链接目标必须拒绝");
    assert_hardlink_error(&error, "轨迹锚点");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(root);
}

#[test]
fn shadow_anchor_rejects_hardlinked_target() {
    let root = root("shadow-anchor");
    let path = root.join("shadow.jsonl");
    let anchor = suffix(&path, ".shadow-anchor");
    let victim = hardlink_victim(&root, &anchor, b"ORIGINAL");
    let error = TraceStore::with_anchor(&path, b"key")
        .append(&step())
        .expect_err("影子锚点硬链接目标必须拒绝");
    assert_hardlink_error(&error, "影子锚点");
    assert_eq!(fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = fs::remove_dir_all(root);
}
