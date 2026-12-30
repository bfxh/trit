//! JSON 数字严格语法（#764）：`-`/`1.`/`1e`/`01` 必须报错。

use std::process::Command;

use trit_fmt::format_json;

#[test]
fn rejects_invalid_number_literals() {
    for source in ["-", "1.", "1e", "1e+", "01", "00", "-01", ".5"] {
        assert!(format_json(source).is_err(), "{source:?}");
    }
}

#[test]
fn accepts_valid_numbers_and_keeps_source_text() {
    for source in ["0", "-0", "10", "0.5", "-1.25", "1e10", "2E-3", "0e+1"] {
        let out = format_json(source).unwrap_or_else(|e| panic!("{source:?}: {e}"));
        assert!(out.starts_with(source), "{source:?} -> {out:?}");
    }
}

#[test]
fn cli_check_fails_on_invalid_json() {
    let path = std::env::temp_dir().join(format!("trit-fmt-764-{}.json", std::process::id()));
    std::fs::write(&path, "-\n").expect("写临时 JSON");
    let status = Command::new(env!("CARGO_BIN_EXE_trit-fmt"))
        .args(["--parser", "json", "--check"])
        .arg(&path)
        .status()
        .expect("跑 trit-fmt");
    std::fs::remove_file(&path).ok();
    assert!(!status.success(), "非法 JSON 的 --check 必须非 0");
}
