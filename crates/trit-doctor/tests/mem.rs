//! `cache` 与 `face` 的集成测试。

use std::fs;

use serde_json::{Value, json};
use trit_doctor::{Face, Status, cache};

#[test]
fn write_json_creates_parent_and_round_trips() {
    let root = std::env::temp_dir().join("trit-doctor-cache-test");
    let _ = fs::remove_dir_all(&root);
    let path = root.join("nested").join("values.json");
    let value = json!({"number": 7, "text": "doctor"});
    assert!(cache::write_json(&path, &value));
    let read: Option<Value> = cache::read_json(&path);
    assert_eq!(read, Some(value));
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn counts_bucket_by_status() {
    let faces = vec![
        Face::new("a", Status::Ok, "e", String::new()),
        Face::new("b", Status::Warn, "e", String::new()),
        Face::new("c", Status::Fail, "e", String::new()),
        Face::new("d", Status::Unavailable, "e", String::new()),
        Face::new("e", Status::Ok, "e", String::new()),
    ];
    let report = trit_doctor::Report {
        tool: "doctor",
        at: "2026-11-22T00:00:00Z".to_string(),
        root: ".".to_string(),
        faces,
    };
    assert_eq!(report.counts(), [2, 1, 1, 1]);
}
