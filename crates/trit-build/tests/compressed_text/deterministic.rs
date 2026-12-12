use super::*;

#[test]
fn compressed_text_is_deterministic_and_conflicts_with_verify_c() {
    let dir = scratch("compressed-deterministic");
    let source = write_source(&dir, "deterministic", "(a & b) | !c\n");
    let first = out_dir(&dir, "first");
    let second = out_dir(&dir, "second");
    let mut hashes = Vec::new();
    for out in [&first, &second] {
        let (manifest, stderr, code) = run_json(&[
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--full",
            "--compress-text",
        ]);
        assert_eq!(code, 0, "{stderr}\n{manifest}");
        hashes.push((
            manifest["outputs"]["truth.csv.gz"]["hash"]
                .as_str()
                .unwrap()
                .to_string(),
            manifest["outputs"]["lookup.c.gz"]["hash"]
                .as_str()
                .unwrap()
                .to_string(),
        ));
    }
    assert_eq!(hashes[0], hashes[1], "gzip 产物必须可复现");

    let (manifest, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out_dir(&dir, "verify-c").to_str().unwrap(),
        "--full",
        "--compress-text",
        "--verify-c",
    ]);
    assert_ne!(code, 0, "verify-c 需要读 truth.csv，不能压缩: {manifest}");
    assert!(
        stderr.contains("--compress-text") && stderr.contains("--verify-c"),
        "{stderr}"
    );
    let _ = fs::remove_dir_all(&dir);
}
