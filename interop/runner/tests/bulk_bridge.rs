//! Mutate one side of the actual command-line bridge. These are rejection tests,
//! not a substitute for running the Lean producer.
use serde_json::{json, Value};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::{
    fs,
    path::{Path, PathBuf},
    process::Command,
};

struct Tmp(PathBuf);
impl Tmp {
    fn new() -> Self {
        static N: AtomicUsize = AtomicUsize::new(0);
        let p = std::env::temp_dir().join(format!(
            "trit-bulk-test-{}-{}",
            std::process::id(),
            N.fetch_add(1, Ordering::Relaxed)
        ));
        fs::create_dir(&p).unwrap();
        Self(p)
    }
}
impl Drop for Tmp {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}
fn fixture() -> (Value, Vec<Value>) {
    let root: Value = serde_json::from_str(include_str!("../../vectors/bulk.json")).unwrap();
    let rows = root["vectors"]
        .as_array()
        .unwrap()
        .iter()
        .map(|v| {
            if let Some(e) = v.get("expect_error") {
                json!({"id":v["id"],"error":e})
            } else {
                json!({"id":v["id"],"expected":v["expected"]})
            }
        })
        .collect();
    (root, rows)
}
fn check(root: &Value, rows: &[Value], expected: i32, diagnostic: &str) {
    let t = Tmp::new();
    let vectors = Path::new(env!("CARGO_MANIFEST_DIR")).join("../vectors");
    for entry in fs::read_dir(vectors).unwrap() {
        let e = entry.unwrap();
        fs::copy(e.path(), t.0.join(e.file_name())).unwrap();
    }
    fs::write(t.0.join("bulk.json"), root.to_string()).unwrap();
    let f = t.0.join("producer.jsonl");
    fs::write(
        &f,
        rows.iter()
            .map(Value::to_string)
            .collect::<Vec<_>>()
            .join("\n"),
    )
    .unwrap();
    let out = Command::new(env!("CARGO_BIN_EXE_trit-interop-runner"))
        .arg("--vectors")
        .arg(&t.0)
        .arg("--bridge")
        .arg(f)
        .args(["--profiles", "bulk"])
        .output()
        .unwrap();
    assert_eq!(
        out.status.code(),
        Some(expected),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    assert!(String::from_utf8_lossy(&out.stderr).contains(diagnostic));
}
#[test]
fn accepts_reference_rows() {
    let (g, r) = fixture();
    check(&g, &r, 0, "");
}
#[test]
fn rejects_missing_extra_and_duplicate() {
    let (g, r) = fixture();
    check(&g, &r[1..], 1, "missing");
    let mut x = r.clone();
    x.push(json!({"id":"bulk.surplus","expected":[]}));
    check(&g, &x, 1, "extra");
    x.pop();
    x.push(r[0].clone());
    check(&g, &x, 1, "duplicate id");
}
#[test]
fn rejects_unknown_collapse_even_if_golden_and_producer_agree() {
    let (mut g, mut r) = fixture();
    let i = r
        .iter()
        .position(|v| v["id"] == "bulk.view.mixed.1")
        .unwrap();
    assert_eq!(r[i]["expected"], json!(["U"]));
    r[i]["expected"] = json!(["F"]);
    check(&g, &r, 1, "FAIL bridge");
    g["vectors"][i]["expected"] = json!(["F"]);
    check(&g, &r, 1, "FAIL bulk Rust");
}
#[test]
fn rejects_both_result_fields_and_duplicate_golden() {
    let (mut g, mut r) = fixture();
    r[0]["error"] = json!("invalid_bitplane");
    check(&g, &r, 1, "FAIL bridge");
    r[0].as_object_mut().unwrap().remove("error");
    let dup = g["vectors"][0].clone();
    g["vectors"].as_array_mut().unwrap().push(dup);
    check(&g, &r, 1, "duplicate golden");
}
