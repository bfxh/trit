//! 链接写穿反向证明：账本与 CAS 锚点拒绝硬链接目标，正常目标仍可写。
use std::fs;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use trit_orch::delivery::{DeliveryEntry, DeliveryJournal, DeliveryState, TOOL};

fn temp_root(tag: &str) -> PathBuf {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let root = std::env::temp_dir().join(format!("trit-link-{tag}-{}-{nanos}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    root
}

fn journal() -> DeliveryJournal {
    DeliveryJournal {
        tool: TOOL.to_owned(),
        packet_id: "p1".to_owned(),
        packet_sha256: "a".repeat(64),
        from: "agent-a".to_owned(),
        to: "agent-b".to_owned(),
        goal: "leak check".to_owned(),
        created_at: 100,
        states: vec![DeliveryEntry {
            state: DeliveryState::Sent,
            at: 100,
            actor: "agent-a".to_owned(),
            evidence: String::new(),
            note: String::new(),
        }],
    }
}

#[test]
fn delivery_save_rejects_hardlink_and_writes_regular_target() {
    let root = temp_root("delivery");
    let ledger = DeliveryJournal::path(&root, "p1");
    fs::create_dir_all(ledger.parent().unwrap()).unwrap();
    let victim = root.join("victim.json");
    fs::write(&victim, b"DO NOT OVERWRITE").unwrap();
    fs::hard_link(&victim, &ledger).unwrap();

    assert!(journal().save(&root).is_err(), "硬链接目标必须拒绝");
    assert_eq!(fs::read(&victim).unwrap(), b"DO NOT OVERWRITE");

    fs::remove_file(&ledger).unwrap();
    let saved = journal().save(&root).unwrap();
    assert_eq!(saved, ledger);
    let loaded = DeliveryJournal::load(&root, "p1").unwrap();
    assert_eq!(loaded.state_names(), vec!["sent"]);
    let _ = fs::remove_dir_all(&root);
}

#[cfg(feature = "tritdb-cas")]
#[test]
fn cas_anchor_rejects_hardlink_and_snapshot_succeeds() {
    use trit_orch::tritdb_backend::{TritDbTraceStore, cas};
    let root = temp_root("cas");
    let db = root.join("trace.wal");
    let cas_root = root.join("cas");
    fs::create_dir_all(&cas_root).unwrap();
    {
        let store = TritDbTraceStore::open(&db).unwrap();
        store
            .append(&trit_orch::TraceEvent::new(
                "t",
                1,
                trit_orch::TraceEventKind::TaskSelected,
                "c",
                101,
            ))
            .unwrap();
    }
    let victim = root.join("victim.anchor");
    fs::write(&victim, b"DO NOT OVERWRITE").unwrap();
    let anchor = cas_root.join("trit-trace.anchor");
    fs::hard_link(&victim, &anchor).unwrap();

    assert!(
        cas::snapshot_wal_with_key(&db, &cas_root, None).is_err(),
        "锚点硬链接目标必须拒绝"
    );
    assert_eq!(fs::read(&victim).unwrap(), b"DO NOT OVERWRITE");

    fs::remove_file(&anchor).unwrap();
    let first = cas::snapshot_wal_with_key(&db, &cas_root, None).unwrap();
    assert!(anchor.is_file());
    assert_eq!(first.parent, None);
    let _ = fs::remove_dir_all(&root);
}
