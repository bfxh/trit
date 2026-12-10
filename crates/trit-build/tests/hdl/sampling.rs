use super::*;

#[test]
fn sampled_hdl_reports_subset_and_checks_last_row() {
    if !simulator_available() {
        eprintln!("跳过：没有 iverilog/vvp");
        return;
    }
    let dir = scratch("sampled");
    let source = dir.join("e.tri");
    fs::write(&source, "a & b & c\n").unwrap();
    let out = dir.join("out");
    let output = Command::new(bin())
        .args([
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--verify-hdl",
        ])
        .env("TRIT_HDL_SAMPLE", "5")
        .output()
        .expect("运行 trit-build");
    let stdout = String::from_utf8_lossy(&output.stdout).into_owned();
    let stderr = String::from_utf8_lossy(&output.stderr).into_owned();
    assert_eq!(output.status.code(), Some(0), "{stderr}\n{stdout}");
    let manifest: serde_json::Value = serde_json::from_str(stdout.trim()).unwrap();
    assert_eq!(manifest["verified"]["hdl"]["rows"], 27usize);
    assert_eq!(
        manifest["verified"]["hdl"]["result"],
        "OK 6 of 27 rows (stride 6)"
    );
    let tb = fs::read_to_string(out.join("design_tb.v")).unwrap();
    assert!(tb.contains("check_row(26);"), "{tb}");
    let _ = fs::remove_dir_all(&dir);
}
