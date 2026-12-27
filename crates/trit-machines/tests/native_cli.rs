//! End-to-end behavior of the `native` NTVM-1 toolchain CLI.

use std::path::PathBuf;
use std::process::Command;

fn bin() -> PathBuf {
    if let Ok(path) = std::env::var("CARGO_BIN_EXE_trit-machines") {
        return PathBuf::from(path);
    }
    let mut dir = std::env::current_exe().expect("current exe");
    dir.pop();
    if dir.ends_with("deps") {
        dir.pop();
    }
    dir.join(format!("trit-machines{}", std::env::consts::EXE_SUFFIX))
}

fn example(name: &str) -> String {
    PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("examples/native")
        .join(name)
        .to_string_lossy()
        .into_owned()
}

fn run(args: &[&str]) -> (String, String, i32) {
    let out = Command::new(bin())
        .args(args)
        .output()
        .expect("failed to run trit-machines");
    (
        String::from_utf8_lossy(&out.stdout).to_string(),
        String::from_utf8_lossy(&out.stderr).to_string(),
        out.status.code().unwrap_or(-1),
    )
}

#[test]
fn native_cli_assembles_disassembles_and_runs() {
    let dot = example("dot3.tvm");
    let (stdout, stderr, code) = run(&["native", "asm", &dot]);
    assert_eq!(code, 0, "stderr={stderr}");
    let asm: serde_json::Value = serde_json::from_str(&stdout).expect("valid json");
    assert_eq!(asm["instructions"], 4);
    assert_eq!(asm["bytes"], 8);
    let hex = asm["hex"].as_str().expect("hex string");

    let (text, stderr, code) = run(&["native", "disasm", hex]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert_eq!(text, "LOAD r0, [0]\nLOAD r1, [1]\nDOT3 r2, r0, r1\nHALT\n");

    let (stdout, stderr, code) = run(&[
        "native", "run", &dot, "--mem", "0=P", "--mem", "1=P", "--fuel", "16",
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    let report: serde_json::Value = serde_json::from_str(&stdout).expect("valid json");
    assert_eq!(report["steps"], 4);
    assert_eq!(report["flag"], "P");
    assert_eq!(report["halted"], true);
    assert_eq!(report["regs"][2].as_str().unwrap(), "P".repeat(81));
}

#[test]
fn native_cli_branches_on_three_way_flag() {
    let br3 = example("br3.tvm");
    let (stdout, stderr, code) = run(&[
        "native", "run", &br3, "--mem", "0=P", "--mem", "1=N", "--mem", "2=Z", "--mem", "3=P",
        "--fuel", "32",
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    let report: serde_json::Value = serde_json::from_str(&stdout).expect("valid json");
    assert_eq!(report["steps"], 5);
    assert_eq!(report["flag"], "P");
    let reg2 = report["regs"][2].as_str().unwrap();
    assert_eq!(&reg2[..1], "P");
    assert!(reg2[1..].chars().all(|c| c == 'Z'), "{reg2}");
}

#[test]
fn native_cli_reports_step_limit_and_syntax_errors() {
    let loop_file = example("loop_fuel.tvm");
    let (_, stderr, code) = run(&["native", "run", &loop_file, "--fuel", "3"]);
    assert_ne!(code, 0);
    assert!(stderr.contains("StepLimit"), "{stderr}");

    let path = std::env::temp_dir().join(format!("trit-native-bad-{}.tvm", std::process::id()));
    std::fs::write(&path, "LOAD r9, [0]\n").expect("write temp file");
    let (_, stderr, code) = run(&["native", "asm", &path.to_string_lossy()]);
    let _ = std::fs::remove_file(&path);
    assert_ne!(code, 0);
    assert!(stderr.contains("第 1 行"), "{stderr}");
    assert!(stderr.contains("寄存器"), "{stderr}");
}
