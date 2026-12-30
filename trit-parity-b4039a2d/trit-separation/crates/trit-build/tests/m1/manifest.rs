use super::*;

#[test]
fn manifest_runs_verilog_job_on_ternary_track() {
    let dir = scratch("manifest");
    fs::write(dir.join("d.v"), DESIGN).expect("写 Verilog");
    let manifest = dir.join("jobs.json");
    fs::write(
        &manifest,
        r#"{"jobs":[
            {"name":"dv","kind":"verilog","source":"d.v","expect":"(a & b) | !c"}
        ]}"#,
    )
    .expect("写清单");
    let out = dir.join("out");
    let (stdout, stderr, code) = run(&[
        "--manifest",
        manifest.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--jobs",
        "2",
    ]);
    assert_eq!(code, 0, "stdout={stdout}\nstderr={stderr}");
    let value: serde_json::Value = serde_json::from_str(&stdout).unwrap();
    assert_eq!(value["failed"], 0);
    assert_eq!(value["jobs"][0]["track"], "ternary");
    assert!(out.join("dv").join("truth.tritbin").exists());
    let _ = fs::remove_dir_all(&dir);
}
