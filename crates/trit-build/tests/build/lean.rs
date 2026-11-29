use super::*;

#[test]
fn default_build_is_lean() {
    let dir = scratch("lean-default");
    let source = dir.join("demo.tri");
    fs::write(&source, "# demo\n(a & b) | !c\n").expect("写源文件");
    let out = dir.join("out");
    let (stdout, stderr, code) =
        run_raw(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    for name in ["expr.txt", "truth.tritbin", "build.json"] {
        assert!(out.join(name).exists(), "缺规范产物 {name}");
    }
    for name in ["truth.csv", "lookup.c", "direct.c", "design.v"] {
        assert!(!out.join(name).exists(), "默认不应写派生 {name}");
    }
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn build_emits_artifacts_and_is_incremental() {
    let dir = scratch("basic");
    let source = dir.join("demo.tri");
    fs::write(&source, "# demo\n(a & b) | !c\n").expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();

    let (stdout, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "构建失败: {stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    for name in [
        "expr.txt",
        "truth.csv",
        "truth.tritbin",
        "lookup.c",
        "build.json",
    ] {
        assert!(out.join(name).exists(), "缺产物 {name}");
    }
    let csv = fs::read_to_string(out.join("truth.csv")).unwrap();
    // 3 变量 → 27 行 + 表头。
    assert_eq!(csv.lines().count(), 28, "{csv}");
    // TRB2 v3：27 + 3（CRC-3）trit → 5 trit/字节 = 6 字节；固定头 19 + 名字段 3×(1+1)。
    let blob = fs::read(out.join("truth.tritbin")).unwrap();
    assert_eq!(&blob[..4], b"TRB2");
    assert_eq!(blob[4], 3, "新产物必须是 v3（带变量名）");
    assert_eq!(blob.len(), 19 + 6 + 6, "blob 大小 {}", blob.len());

    // 第二次：命中缓存，不重写产物。
    let (stdout2, _, code2) = run(&[src, "--out", outdir]);
    assert_eq!(code2, 0);
    assert!(stdout2.contains("\"cached\":true"), "{stdout2}");

    // 改源文件 ⇒ 换 key ⇒ 重新构建。
    fs::write(&source, "# demo\na & b\n").expect("改写源文件");
    let (stdout3, _, code3) = run(&[src, "--out", outdir]);
    assert_eq!(code3, 0);
    assert!(stdout3.contains("\"cached\":false"), "{stdout3}");

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn check_detects_tampered_artifact() {
    let dir = scratch("tamper");
    let source = dir.join("demo.tri");
    fs::write(&source, "a ^ b\n").expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();
    let (_, stderr, code) = run(&[src, "--out", outdir]);
    assert_eq!(code, 0, "{stderr}");

    let (stdout, _, code) = run(&[src, "--out", outdir, "--check"]);
    assert_eq!(code, 0, "{stdout}");

    fs::write(out.join("truth.tritbin"), b"tampered").expect("篡改");
    let (stdout, stderr, code) = run(&[src, "--out", outdir, "--check"]);
    assert_ne!(code, 0, "篡改后 --check 必须失败");
    assert!(stdout.contains("\"ok\":false"), "{stdout}");
    assert!(stderr.contains("产物校验失败"), "{stderr}");

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn compact_build_stores_only_canonical_artifacts() {
    let dir = scratch("compact");
    let source = dir.join("demo.tri");
    fs::write(&source, "a & b & c & d\n").expect("写源文件");
    let out = dir.join("out");
    let src = source.to_str().unwrap();
    let outdir = out.to_str().unwrap();

    let (stdout, stderr, code) = run(&[src, "--out", outdir, "--compact"]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    assert!(out.join("expr.txt").exists());
    assert!(out.join("truth.tritbin").exists());
    assert!(!out.join("truth.csv").exists(), "compact 不应写 CSV");
    assert!(!out.join("lookup.c").exists(), "compact 不应写 lookup.c");

    // 用规范产物重生成派生文件，证明 compact 不是丢数据。
    let decoded = dir.join("decoded");
    let blob = out.join("truth.tritbin");
    let (_, stderr, code) = run(&[
        "--decode",
        blob.to_str().unwrap(),
        "--out",
        decoded.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(decoded.join("truth.csv").exists());
    assert!(decoded.join("lookup.c").exists());
    assert_eq!(
        fs::read_to_string(decoded.join("truth.csv"))
            .unwrap()
            .lines()
            .count(),
        82,
        "4 变量 → 81 行 + 表头"
    );

    let _ = fs::remove_dir_all(&dir);
}
