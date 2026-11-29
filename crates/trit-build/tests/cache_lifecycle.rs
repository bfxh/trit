//! 缓存生命周期压力测试：多份 manifest、字节预算、共享 blob、损坏清单/缺失 blob、
//! 全产物物化、`--check` 多坏件与 gc/top/stats 边界。

mod common;

use std::fs;
use std::path::{Path, PathBuf};

use common::{
    blob_path, manifests, only_manifest, out_dir, output_hash, run_json, run_raw, scratch,
    set_mtime, write_blob, write_source,
};

fn build_lean(source: &Path, out: &Path) -> serde_json::Value {
    let (manifest, stderr, code) =
        run_json(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
    manifest
}

fn build_full(source: &Path, out: &Path) -> serde_json::Value {
    let (manifest, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
    ]);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
    manifest
}

fn build_many(dir: &Path, out: &Path, count: usize) -> Vec<(PathBuf, PathBuf)> {
    let mut known = Vec::<PathBuf>::new();
    let mut cases = Vec::new();
    for index in 0..count {
        let source = write_source(
            dir,
            &format!("case-{index}"),
            &format!("# synthetic case {index}\na & b\n"),
        );
        let manifest = build_lean(&source, out);
        assert_eq!(manifest["cached"], false, "case {index}: {manifest}");
        let current = manifests(out);
        let fresh = current
            .iter()
            .find(|path| !known.contains(path))
            .unwrap_or_else(|| panic!("case {index}: 没有新 manifest"));
        known.push(fresh.clone());
        set_mtime(fresh, 100 + index as u64);
        cases.push((source, fresh.clone()));
    }
    assert_eq!(known.len(), count);
    cases
}

fn prune(out: &Path, keep: usize, max_bytes: Option<u64>) -> serde_json::Value {
    let mut args = vec![
        "--cache".to_string(),
        "prune".to_string(),
        "--cache-keep".to_string(),
        keep.to_string(),
        "--out".to_string(),
        out.to_str().unwrap().to_string(),
    ];
    if let Some(limit) = max_bytes {
        args.push("--cache-max-bytes".to_string());
        args.push(limit.to_string());
    }
    let borrowed = args.iter().map(String::as_str).collect::<Vec<_>>();
    let (report, stderr, code) = run_json(&borrowed);
    assert_eq!(code, 0, "prune 失败: {stderr}\n{report}");
    report
}

#[test]
fn prune_keeps_newest_manifests_and_surviving_keys_still_hit() {
    let dir = scratch("prune-many");
    let out = out_dir(&dir, "many");
    let cases = build_many(&dir, &out, 12);
    assert_eq!(manifests(&out).len(), 12);

    let report = prune(&out, 5, None);
    assert_eq!(report["kept_manifests"], 5, "{report}");
    assert_eq!(report["removed_manifests"], 7, "{report}");
    assert_eq!(report["limited_by"], "manifest_count", "{report}");
    assert_eq!(manifests(&out).len(), 5);
    for (_, path) in cases.iter().take(7) {
        assert!(!path.exists(), "旧 manifest 未删除: {}", path.display());
    }
    for (_, path) in cases.iter().skip(7) {
        assert!(path.exists(), "最新 manifest 被误删: {}", path.display());
    }

    let (stdout, stderr, code) = run_raw(&[
        cases[11].0.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(
        stdout.contains("\"cached\":true"),
        "最新键必须命中: {stdout}"
    );

    let (stdout, stderr, code) =
        run_raw(&[cases[0].0.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(
        stdout.contains("\"cached\":false"),
        "旧键删掉后必须重建: {stdout}"
    );
}

#[test]
fn zero_byte_budget_keeps_exactly_one_manifest() {
    let dir = scratch("budget-zero");
    let out = out_dir(&dir, "many");
    let cases = build_many(&dir, &out, 6);
    let report = prune(&out, 6, Some(0));
    assert_eq!(report["kept_manifests"], 1, "{report}");
    assert_eq!(report["removed_manifests"], 5, "{report}");
    assert_eq!(report["limited_by"], "max_bytes", "{report}");
    assert!(
        report["kept_stored_bytes"].as_u64().unwrap_or(0) > 0,
        "{report}"
    );
    assert_eq!(manifests(&out).len(), 1);
    assert!(cases[5].1.exists(), "最新 manifest 必须保留");
    for (_, path) in cases.iter().take(5) {
        assert!(!path.exists(), "旧 manifest 未删除: {}", path.display());
    }

    let (stdout, _, code) =
        run_raw(&[cases[5].0.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0);
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
}

#[test]
fn generous_budget_is_limited_by_count_and_marks_not_reached() {
    let dir = scratch("budget-generous");
    let out = out_dir(&dir, "many");
    build_many(&dir, &out, 6);
    let report = prune(&out, 3, Some(10_000_000));
    assert_eq!(report["kept_manifests"], 3, "{report}");
    assert_eq!(report["removed_manifests"], 3, "{report}");
    assert_eq!(report["limited_by"], "manifest_count", "{report}");
}

#[test]
fn prune_keep_zero_is_normalized_to_one() {
    let dir = scratch("keep-zero");
    let out = out_dir(&dir, "many");
    build_many(&dir, &out, 4);
    let report = prune(&out, 0, None);
    assert_eq!(report["kept_manifests"], 1, "{report}");
    assert_eq!(report["removed_manifests"], 3, "{report}");
    assert_eq!(manifests(&out).len(), 1);
}

#[test]
fn empty_cache_prune_is_a_noop() {
    let dir = scratch("prune-empty");
    let out = out_dir(&dir, "empty");
    let report = prune(&out, 4, None);
    assert_eq!(report["kept_manifests"], 0, "{report}");
    assert_eq!(report["removed_manifests"], 0, "{report}");
    assert_eq!(report["limited_by"], "manifest_count", "{report}");
    assert_eq!(report["gc"]["removed_files"], 0, "{report}");
}

#[test]
fn corrupt_manifest_is_tolerated_by_stats_and_prune() {
    let dir = scratch("corrupt-manifest");
    let out = out_dir(&dir, "many");
    build_many(&dir, &out, 3);
    let corrupt = out.join(".trit-cache").join("corrupt.json");
    fs::write(&corrupt, "{not json").unwrap();
    set_mtime(&corrupt, 999);

    let (report, stderr, code) = run_json(&[
        "--cache",
        "prune",
        "--cache-keep",
        "2",
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert_eq!(report["kept_manifests"], 2, "{report}");
    assert_eq!(report["removed_manifests"], 2, "{report}");
    assert!(corrupt.exists(), "最新坏清单按 mtime 仍会保留");
    assert_eq!(manifests(&out).len(), 2);

    let (stats, stderr, code) = run_json(&["--cache", "stats", "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert_eq!(stats["manifest_files"], 2, "{stats}");
    assert_eq!(stats["manifests"], 1, "{stats}");
}

#[test]
fn missing_referenced_blob_forces_rebuild_and_check_recovers() {
    let dir = scratch("missing-blob");
    let source = write_source(&dir, "missing", "a & b\n");
    let out = out_dir(&dir, "missing");
    let manifest = build_lean(&source, &out);
    let hash = output_hash(&manifest, "truth.tritbin");
    let blob = blob_path(&out, &hash).expect("blob 应存在");
    fs::remove_file(&blob).unwrap();
    fs::remove_file(out.join("truth.tritbin")).unwrap();

    let (stdout, stderr, code) =
        run_raw(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(
        stdout.contains("\"cached\":false"),
        "缺 blob 必须重建: {stdout}"
    );
    assert!(out.join("truth.tritbin").is_file());
    let (check, _, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--check",
    ]);
    assert_eq!(code, 0, "{check}");
    assert_eq!(check["ok"], true, "{check}");
}

#[test]
fn corrupt_blob_forces_rebuild_for_each_format() {
    let dir = scratch("corrupt-blob");
    for artifact in ["truth.tritbin", "lookup.c"] {
        let source = write_source(&dir, &format!("corrupt-{artifact}"), "a & b\n");
        let out = out_dir(&dir, &format!("corrupt-{artifact}"));
        let manifest = build_full(&source, &out);
        let hash = output_hash(&manifest, artifact);
        let blob = blob_path(&out, &hash).expect("blob 应存在");
        fs::write(&blob, b"corrupt payload").unwrap();
        fs::remove_file(out.join(artifact)).unwrap();
        let (stdout, stderr, code) = run_raw(&[
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--full",
        ]);
        assert_eq!(code, 0, "{artifact}: {stderr}");
        assert!(
            stdout.contains("\"cached\":false"),
            "{artifact} 坏 blob 必须重建: {stdout}"
        );
        assert!(out.join(artifact).is_file(), "{artifact} 未恢复");
    }
}

#[test]
fn every_manifest_output_is_materialized_from_blobs() {
    let dir = scratch("materialize");
    let source = write_source(&dir, "materialize", "a & b | !c\n");
    let out = out_dir(&dir, "materialize");
    let manifest = build_full(&source, &out);
    let outputs = manifest["outputs"].as_object().expect("outputs");
    assert!(outputs.len() >= 4, "{manifest}");
    for name in outputs.keys() {
        fs::remove_file(out.join(name)).unwrap();
    }

    let (stdout, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
    for (name, info) in outputs {
        let path = out.join(name);
        assert!(path.is_file(), "未物化 {name}");
        let bytes = fs::read(&path).unwrap();
        let expected = info["hash"].as_str().unwrap();
        assert_eq!(
            trit_build_test_hash(&bytes),
            expected,
            "物化内容哈希不符: {name}"
        );
    }
}

/// 与 trit-build 的 FNV-1a 16 位哈希保持一致，只用于测试断言。
fn trit_build_test_hash(bytes: &[u8]) -> String {
    let mut hash = 0xcbf2_9ce4_8422_2325u64;
    for byte in bytes {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    format!("{hash:016x}")
}

#[test]
fn check_reports_all_tampered_outputs_and_keeps_first_failure_contract() {
    let dir = scratch("check-bad");
    let source = write_source(&dir, "check", "a & b\n");
    let out = out_dir(&dir, "check");
    build_full(&source, &out);
    for name in ["truth.csv", "lookup.c", "truth.tritbin"] {
        fs::write(out.join(name), b"tampered").unwrap();
    }
    let (report, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--check",
        "--full",
    ]);
    assert_ne!(code, 0);
    let bad = report["bad"].as_array().expect("bad array");
    assert_eq!(bad.len(), 3, "{report}");
    assert!(stderr.contains("产物校验失败"), "{stderr}");
}

#[test]
fn check_without_manifest_and_after_prune_fails_with_actionable_errors() {
    let dir = scratch("check-missing");
    let source = write_source(&dir, "check", "a & b\n");
    let out = out_dir(&dir, "check");
    let (_, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--check",
    ]);
    assert_ne!(code, 0);
    assert!(stderr.contains("没有缓存清单"), "{stderr}");

    let manifest = build_lean(&source, &out);
    assert_eq!(manifest["cached"], false);
    set_mtime(&only_manifest(&out), 1);
    let source2 = write_source(&dir, "check-2", "a & b & c\n");
    build_lean(&source2, &out);
    prune(&out, 1, None);
    let (_, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--check",
    ]);
    assert_ne!(code, 0);
    assert!(stderr.contains("没有缓存清单"), "{stderr}");
}

#[test]
fn gc_reclaims_multiple_garbage_blobs_but_keeps_referenced() {
    let dir = scratch("gc");
    let source = write_source(&dir, "gc", "a & b\n");
    let out = out_dir(&dir, "gc");
    let manifest = build_lean(&source, &out);
    let referenced = output_hash(&manifest, "truth.tritbin");
    for index in 0..5 {
        write_blob(&out, &format!("{index:016x}"), b"garbage");
    }
    let (report, stderr, code) = run_json(&["--cache", "gc", "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(report["removed_files"].as_u64().unwrap() >= 5, "{report}");
    assert!(blob_path(&out, &referenced).is_some(), "引用 blob 被误删");

    let (stats, _, code) = run_json(&["--cache", "stats", "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0);
    assert_eq!(stats["unreferenced_blobs"], 0, "{stats}");
}

#[test]
fn cache_top_zero_limit_and_reference_counts_are_defined() {
    let dir = scratch("top");
    let out = out_dir(&dir, "top");
    let source = write_source(&dir, "top-a", "# a\na & b\n");
    build_lean(&source, &out);
    let source2 = write_source(&dir, "top-b", "# b\na & b\n");
    build_lean(&source2, &out);

    let (report, stderr, code) = run_json(&[
        "--cache",
        "top",
        "--cache-top",
        "0",
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert_eq!(report["top_limit"], 1, "{report}");
    let rows = report["top"].as_array().expect("top");
    assert_eq!(rows.len(), 1, "{report}");
    assert!(
        rows[0]["referenced_by_manifests"].as_u64().unwrap_or(0) >= 2,
        "共享产物应至少被两份 manifest 引用: {report}"
    );

    let (empty_top, _, code) = run_json(&[
        "--cache",
        "top",
        "--out",
        out_dir(&dir, "none").to_str().unwrap(),
    ]);
    assert_eq!(code, 0);
    assert_eq!(empty_top["blobs"], 0, "{empty_top}");
    assert_eq!(empty_top["top"].as_array().unwrap().len(), 0);
}

#[test]
fn shared_blobs_are_not_double_counted_against_the_budget() {
    let dir = scratch("shared-budget");
    let out = out_dir(&dir, "shared");
    build_many(&dir, &out, 2);
    let unlimited = prune(&out, 2, None);
    let unique_bytes = unlimited["kept_stored_bytes"].as_u64().unwrap();
    assert!(unique_bytes > 0, "{unlimited}");

    let report = prune(&out, 2, Some(unique_bytes));
    assert_eq!(report["kept_manifests"], 2, "{report}");
    assert_eq!(report["limited_by"], "not_reached", "{report}");
    assert_eq!(report["kept_stored_bytes"], unique_bytes, "{report}");
}
