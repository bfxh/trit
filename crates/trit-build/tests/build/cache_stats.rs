use super::*;

#[test]
fn cache_stats_report_compression_and_gc_removes_garbage() {
    let dir = scratch("cache-stats");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b & c & d\n").expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();
    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");

    let (stdout, _, code) = run(&["--cache", "stats", "--out", outdir]);
    assert_eq!(code, 0);
    let stats: serde_json::Value = serde_json::from_str(stdout.trim()).expect("stats JSON");
    assert!(stats["blobs"].as_u64().unwrap_or(0) > 0, "{stats}");
    assert!(
        stats["stored_bytes"].as_u64().unwrap_or(0) < stats["logical_bytes"].as_u64().unwrap_or(0),
        "{stats}"
    );

    // 放一个格式合法但没有 manifest 引用的 blob，gc 必须删掉它。
    let garbage = out
        .join(".trit-cache")
        .join("blobs")
        .join("deadbeefdeadbeef");
    fs::write(&garbage, b"garbage").expect("写垃圾 blob");
    let (stdout, _, code) = run(&["--cache", "gc", "--out", outdir]);
    assert_eq!(code, 0);
    let gc: serde_json::Value = serde_json::from_str(stdout.trim()).expect("gc JSON");
    assert!(gc["removed_files"].as_u64().unwrap_or(0) >= 1, "{gc}");
    assert!(!garbage.exists(), "未引用 blob 应被删除");

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn rejects_multi_line_source_and_list_limits() {
    let dir = scratch("bad");
    let source = dir.join("bad.tri");
    fs::write(&source, "a & b\nc | d\n").expect("写源文件");
    let outdir = dir.join("out");
    let (_, stderr, code) = run(&[source.to_str().unwrap(), "--out", outdir.to_str().unwrap()]);
    assert_ne!(code, 0);
    assert!(stderr.contains("只能有一条表达式"), "{stderr}");
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn cache_prune_keeps_latest_manifest_and_collects_old_blobs() {
    let dir = scratch("cache-prune");
    let source = dir.join("demo.tri");
    let out = dir.join("out");
    let outdir = out.to_str().unwrap();
    fs::write(&source, "a & b\n").expect("写源文件");
    let src = source.to_str().unwrap();

    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");
    let cache = out.join(".trit-cache");
    let first_manifest = fs::read_dir(&cache)
        .expect("读缓存目录")
        .filter_map(|entry| entry.ok())
        .map(|entry| entry.path())
        .find(|path| path.extension().and_then(|ext| ext.to_str()) == Some("json"))
        .expect("第一份 manifest");

    fs::write(&source, "a & b & c\n").expect("改写源文件");
    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");

    // 明确把第一份 manifest 调旧，避免同秒 mtime 并列。
    let file = fs::File::options()
        .write(true)
        .open(&first_manifest)
        .expect("打开第一份 manifest");
    file.set_times(
        fs::FileTimes::new()
            .set_modified(std::time::SystemTime::UNIX_EPOCH + std::time::Duration::from_secs(1)),
    )
    .expect("调旧 manifest");

    let (stdout, _, code) = run_raw(&["--cache", "prune", "--cache-keep", "1", "--out", outdir]);
    assert_eq!(code, 0, "{stdout}");
    let prune: serde_json::Value = serde_json::from_str(stdout.trim()).expect("prune JSON");
    assert_eq!(prune["kept_manifests"], 1, "{prune}");
    assert_eq!(prune["removed_manifests"], 1, "{prune}");
    assert!(!first_manifest.exists(), "旧 manifest 应被删除");

    // 最新 manifest 仍应命中缓存，旧 blob 已被回收。
    let (stdout, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
    let (stats, _, code) = run_raw(&["--cache", "stats", "--out", outdir]);
    assert_eq!(code, 0, "{stats}");
    let stats: serde_json::Value = serde_json::from_str(stats.trim()).expect("stats JSON");
    assert_eq!(stats["manifest_files"], 1, "{stats}");

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn cache_miss_when_artifact_was_tampered() {
    let dir = scratch("cache-tamper");
    let source = dir.join("demo.tri");
    fs::write(
        &source,
        "a & b & c
",
    )
    .expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();
    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");
    fs::write(
        out.join("lookup.c"),
        "/* tampered */
",
    )
    .expect("篡改");
    let (stdout, _, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0);
    assert!(
        stdout.contains("\"cached\":false"),
        "篡改后必须重建: {stdout}"
    );
    let _ = fs::remove_dir_all(&dir);
}
