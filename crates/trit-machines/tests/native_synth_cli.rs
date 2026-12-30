//! CLI behavior of `trit-machines native synth`.

use std::process::Command;

fn bin() -> &'static str {
    env!("CARGO_BIN_EXE_trit-machines")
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
    assert_eq!(report["bool_network"]["nodes"], 9);
    assert_eq!(report["bool_network"]["tables"], "e080f8e0e0f8cac0fc");
    assert_eq!(report["bool_network"]["checked"], 3211);
    assert_eq!(report["bool_network"]["mismatches"], 0);
    assert_eq!(report["bool_network"]["passed"], true);
    assert_eq!(report["quick_fragment"]["available"], true);
    assert_eq!(report["quick_fragment"]["entries"][0]["start"], 3);
    assert_eq!(report["quick_fragment"]["entries"][0]["span"], 96);
    assert_eq!(report["quick_fragment"]["entries"][0]["replacement"], 8);
}
