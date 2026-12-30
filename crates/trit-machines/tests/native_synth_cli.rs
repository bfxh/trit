//! CLI behavior of `trit-machines native synth`.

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

#[test]
fn native_cli_synth_reports_the_search_and_equivalence() {
    let out = Command::new(bin())
        .args(["native", "synth", "--bound"])
        .output()
        .expect("failed to run trit-machines");
    assert_eq!(
        out.status.code(),
        Some(0),
        "stderr={}",
        String::from_utf8_lossy(&out.stderr)
    );
    let report: serde_json::Value = serde_json::from_slice(&out.stdout).expect("valid json");
    assert_eq!(report["template"]["tested"], 625);
    assert_eq!(report["template"]["distinct_outputs"], 379);
    assert_eq!(
        report["template"]["round23_hits"],
        serde_json::json!([102, 110])
    );
    assert_eq!(report["candidate13"]["program"]["instructions"], 13);
    assert_eq!(report["candidate13"]["equivalence"]["full"], true);
    assert_eq!(report["candidate9"]["program"]["instructions"], 9);
    assert_eq!(report["candidate9"]["equivalence"]["output_only"], true);
    assert_eq!(report["candidate9"]["equivalence"]["full"], false);
    assert_eq!(report["lower_bound"]["layers"][3]["states"], 45468);
    assert_eq!(report["lower_bound"]["closure"]["all_four"], 0);
}
