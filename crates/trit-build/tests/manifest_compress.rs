//! 清单构建也要透传 `--compress-text`，不能静默只压单源。

mod common;

use std::fs;

use common::{out_dir, run_json, scratch, write_source};

#[test]
fn manifest_jobs_can_emit_compressed_text() {
    let dir = scratch("manifest-compress");
    let source = write_source(&dir, "m", "(a & b) | !c\n");
    let manifest = dir.join("jobs.json");
    let json = serde_json::json!({
        "jobs": [{"name": "m", "kind": "ternary", "source": source.display().to_string()}]
    });
    fs::write(&manifest, json.to_string()).expect("写清单");
    let out = out_dir(&dir, "out");

    let (summary, stderr, code) = run_json(&[
        "--manifest",
        manifest.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
        "--compress-text",
    ]);
    assert_eq!(code, 0, "{stderr}\n{summary}");
    assert_eq!(summary["failed"], 0, "{summary}");
    let job_out = out.join("m");
    assert!(job_out.join("truth.csv.gz").is_file(), "{summary}");
    assert!(job_out.join("lookup.c.gz").is_file(), "{summary}");
    assert!(!job_out.join("truth.csv").exists(), "压缩模式不应写裸 CSV");
    let build = fs::read_to_string(job_out.join("build.json")).unwrap();
    assert!(build.contains("\"compressText\":true"), "{build}");
    let _ = fs::remove_dir_all(&dir);
}
