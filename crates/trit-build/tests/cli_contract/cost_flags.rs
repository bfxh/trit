use super::*;

#[test]
fn unknown_enum_values_are_rejected_with_actionable_messages() {
    let dir = scratch("unknown-enums");
    let source = write_source(&dir, "ok", "a & b\n");
    let out = out_dir(&dir, "unknown");
    let outdir = out.to_str().unwrap();
    for (extra, needle) in [
        (["--algebra", "rock"].as_slice(), "未知的三值语义"),
        (["--backend", "nope"].as_slice(), "未知的产物后端"),
        (
            ["--cost", "power"].as_slice(),
            "nodes / gates / area / latency",
        ),
        (["--cache", "unknown"].as_slice(), "未知缓存动作"),
    ] {
        let mut args = vec![source.to_str().unwrap(), "--out", outdir];
        args.extend(extra);
        expect_failure(&args, needle);
    }
    assert!(!out.join("build.json").exists(), "失败不得留下 build.json");
}
