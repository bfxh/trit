use super::*;

#[test]
fn cache_blob_restores_missing_artifact() {
    let dir = scratch("cache-blob");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b\n").expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();

    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");
    let before = fs::read(out.join("lookup.c")).expect("读产物");

    // 删掉输出，但 blob 还在：下一次应命中缓存并从 blob 还原，而不是重建。
    fs::remove_file(out.join("lookup.c")).expect("删产物");
    let (stdout, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
    assert_eq!(fs::read(out.join("lookup.c")).expect("还原产物"), before);

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn tri_ignored_options_do_not_split_cache() {
    let dir = scratch("tri-cache-key");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b\n").expect("写源文件");
    let out = dir.join("out");

    // .tri 上 --expect / --output 不参与产物；带它们构建后，不带也应命中同一份缓存。
    let (stdout, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
        "--expect",
        "a & b",
        "--output",
        "foo",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");

    let (stdout, stderr, code) = run(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
    let (stats, _, _) = run_raw(&["--cache", "stats", "--out", out.to_str().unwrap()]);
    let stats: serde_json::Value = serde_json::from_str(stats.trim()).expect("stats JSON");
    assert_eq!(stats["manifest_files"], 1, "{stats}");
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn no_cache_build_skips_cache_directory() {
    let dir = scratch("no-cache");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b\n").expect("写源文件");
    let out = dir.join("out");
    let (stdout, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
        "--no-cache",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    assert!(!out.join(".trit-cache").exists(), "no-cache 不应写缓存目录");
    for name in [
        "expr.txt",
        "truth.csv",
        "truth.tritbin",
        "lookup.c",
        "build.json",
    ] {
        assert!(out.join(name).exists(), "缺产物 {name}");
    }
    let _ = fs::remove_dir_all(&dir);
}
