use super::*;

#[test]
fn cache_top_lists_largest_blobs() {
    let dir = scratch("cache-top");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b & c & d\n").expect("写源文件");
    let out = dir.join("out");
    let (_, stderr, code) = run(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");

    let (stdout, _, code) = run_raw(&[
        "--cache",
        "top",
        "--cache-top",
        "2",
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0);
    let top: serde_json::Value = serde_json::from_str(stdout.trim()).expect("top JSON");
    let rows = top["top"].as_array().expect("top array");
    assert!(rows.len() <= 2, "{top}");
    let mut last = u64::MAX;
    for row in rows {
        let stored = row["stored"].as_u64().expect("stored");
        assert!(stored <= last, "top 必须按 stored 降序：{top}");
        last = stored;
        assert!(row["hash"].as_str().is_some(), "{top}");
        assert!(
            matches!(row["encoding"].as_str(), Some("gzip" | "raw")),
            "{top}"
        );
    }
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn cache_prune_after_build_keeps_latest_manifest() {
    let dir = scratch("cache-prune-after");
    let source = dir.join("demo.tri");
    let out = dir.join("out");
    fs::write(&source, "a & b\n").expect("写源文件");
    let (_, stderr, code) = run(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    let cache = out.join(".trit-cache");
    let first_manifest = fs::read_dir(&cache)
        .expect("读缓存目录")
        .filter_map(|entry| entry.ok())
        .map(|entry| entry.path())
        .find(|path| path.extension().and_then(|ext| ext.to_str()) == Some("json"))
        .expect("第一份 manifest");

    let file = fs::File::options()
        .write(true)
        .open(&first_manifest)
        .expect("打开第一份 manifest");
    file.set_times(
        fs::FileTimes::new()
            .set_modified(std::time::SystemTime::UNIX_EPOCH + std::time::Duration::from_secs(1)),
    )
    .expect("调旧 manifest");

    fs::write(&source, "a & b & c\n").expect("改写源文件");
    let (stdout, stderr, code) = run(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--cache-prune-after",
        "--cache-keep",
        "1",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    let (stats, _, _) = run_raw(&["--cache", "stats", "--out", out.to_str().unwrap()]);
    let stats: serde_json::Value = serde_json::from_str(stats.trim()).expect("stats JSON");
    assert_eq!(stats["manifest_files"], 1, "{stats}");
    assert!(!first_manifest.exists(), "prune-after 应回收旧 manifest");
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn cache_prune_respects_byte_budget() {
    let dir = scratch("cache-budget");
    let source = dir.join("demo.tri");
    let out = dir.join("out");
    fs::write(&source, "a & b\n").expect("写源文件");
    let (_, stderr, code) = run(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");

    let cache = out.join(".trit-cache");
    let first_manifest = fs::read_dir(&cache)
        .expect("读缓存目录")
        .filter_map(|entry| entry.ok())
        .map(|entry| entry.path())
        .find(|path| path.extension().and_then(|ext| ext.to_str()) == Some("json"))
        .expect("第一份 manifest");
    let file = fs::File::options()
        .write(true)
        .open(&first_manifest)
        .expect("打开第一份 manifest");
    file.set_times(
        fs::FileTimes::new()
            .set_modified(std::time::SystemTime::UNIX_EPOCH + std::time::Duration::from_secs(1)),
    )
    .expect("调旧 manifest");

    fs::write(&source, "a & b & c\n").expect("改写源文件");
    let (_, stderr, code) = run(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");

    // manifest 数上限放到 99，只靠 1 字节预算强制回收旧清单。
    let (stdout, stderr, code) = run_raw(&[
        "--cache",
        "prune",
        "--cache-keep",
        "99",
        "--cache-max-bytes",
        "1",
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    let prune: serde_json::Value = serde_json::from_str(stdout.trim()).expect("prune JSON");
    assert_eq!(prune["kept_manifests"], 1, "{prune}");
    assert_eq!(prune["removed_manifests"], 1, "{prune}");
    assert_eq!(prune["limited_by"], "max_bytes", "{prune}");
    let _ = fs::remove_dir_all(&dir);
}
