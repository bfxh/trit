//! `--check` 必须拒绝「两份模数不一致」的证书：只改一处模数就能换命题。

use std::path::PathBuf;
use std::process::Command;

fn trit_bin() -> PathBuf {
    if let Ok(path) = std::env::var("CARGO_BIN_EXE_trit") {
        return PathBuf::from(path);
    }
    let mut dir = std::env::current_exe().expect("current exe");
    dir.pop();
    if dir.ends_with("deps") {
        dir.pop();
    }
    dir.join(format!("trit{}", std::env::consts::EXE_SUFFIX))
}

fn scratch(name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name)
}

fn run(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(trit_bin())
        .args(args)
        .output()
        .expect("failed to run trit binary");
    (
        String::from_utf8_lossy(&output.stdout).to_string(),
        String::from_utf8_lossy(&output.stderr).to_string(),
        output.status.code().unwrap_or(-1),
    )
}

#[test]
fn modulus_mismatch_is_rejected() {
    let cert = scratch("modn_half_modulus.json");
    let _ = std::fs::remove_file(&cert);
    let (_, stderr, code) = run(&[
        "prove",
        "--mod-n",
        "5",
        "(x+1)^2",
        "x^2+2*x+1",
        "--cert",
        cert.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "stderr={stderr}");

    // 只改 certificate 里的模数，不动 field。两处不一致 ⇒ 必须先拒，
    // 否则 `--check` 会拿 7 去复核一个当初按 5 发的命题。
    let text = std::fs::read_to_string(&cert).expect("读证书");
    let mut value: serde_json::Value = serde_json::from_str(&text).expect("证书是 JSON");
    value["certificate"]["modulus"] = serde_json::json!(7);
    std::fs::write(&cert, serde_json::to_string_pretty(&value).expect("序列化")).expect("写回证书");

    let (stdout, stderr, code) = run(&["prove", "--check", cert.to_str().unwrap()]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("不一致"), "{stderr}");
}
