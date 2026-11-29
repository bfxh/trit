use super::*;

#[test]
fn c_runtime_rejects_tampered_blob() {
    let Some(cc) = compiler() else {
        eprintln!("跳过：本机没有 C 编译器（CI 的 ubuntu-latest 有 cc）");
        return;
    };
    let dir = scratch("tamper");
    let source = dir.join("e.tri");
    fs::write(&source, "a ^ b\n").expect("写源文件");
    let out_dir = dir.join("out");
    let built = Command::new(bin())
        .arg(&source)
        .arg("--out")
        .arg(&out_dir)
        .arg("--full")
        .output()
        .expect("运行 trit-build");
    assert!(
        built.status.success(),
        "{}",
        String::from_utf8_lossy(&built.stderr)
    );

    let blob_path = out_dir.join("truth.tritbin");
    let mut bytes = fs::read(&blob_path).unwrap();
    let last = bytes.len() - 1;
    bytes[last] ^= 0b101;
    fs::write(&blob_path, &bytes).unwrap();

    let harness = compile(&cc, &dir);
    let run = Command::new(&harness)
        .arg(&blob_path)
        .output()
        .expect("运行 harness");
    let stdout = String::from_utf8_lossy(&run.stdout);
    assert!(!run.status.success(), "篡改后必须失败：{stdout}");
    assert!(stdout.starts_with("error "), "{stdout}");
    let _ = fs::remove_dir_all(&dir);
}
