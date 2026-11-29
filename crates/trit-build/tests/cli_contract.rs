//! CLI 契约测试：非法枚举、互斥 flag、`--cache-max-bytes` 作用域、坏源文件、
//! Verilog 派生边界、解码失败与 stdin/缺参行为。目的不是重复单元测试，而是锁死
//! `trit-build` 对外命令行的失败语义。

mod common;

use std::fs;

use common::{out_dir, run_json, run_raw, scratch, write_source};

fn expect_failure(args: &[&str], needle: &str) -> String {
    let (stdout, stderr, code) = run_raw(args);
    assert_ne!(code, 0, "命令应失败: {args:?}\nstdout={stdout}");
    assert!(
        stderr.contains(needle),
        "stderr 缺少 {needle:?}: {stderr}\nstdout={stdout}"
    );
    stderr
}

#[test]
fn unknown_enum_values_are_rejected_with_actionable_messages() {
    let dir = scratch("unknown-enums");
    let source = write_source(&dir, "ok", "a & b\n");
    let out = out_dir(&dir, "unknown");
    let outdir = out.to_str().unwrap();
    for (extra, needle) in [
        (["--algebra", "rock"].as_slice(), "未知的三值语义"),
        (["--backend", "nope"].as_slice(), "未知的产物后端"),
        (["--cost", "area"].as_slice(), "未知代价模型"),
        (["--cache", "unknown"].as_slice(), "未知缓存动作"),
    ] {
        let mut args = vec![source.to_str().unwrap(), "--out", outdir];
        args.extend(extra);
        expect_failure(&args, needle);
    }
    assert!(!out.join("build.json").exists(), "失败不得留下 build.json");
}

#[test]
fn flags_that_change_the_product_conflict_with_compact() {
    let dir = scratch("compact-conflicts");
    let source = write_source(&dir, "ok", "a & b\n");
    let out = out_dir(&dir, "compact");
    for extra in [
        ["--compact", "--emit-verilog"].as_slice(),
        ["--compact", "--verify-hdl"].as_slice(),
        ["--compact", "--emit-gpu"].as_slice(),
        ["--compact", "--verify-c"].as_slice(),
        ["--compact", "--backend", "direct"].as_slice(),
    ] {
        let mut args = vec![source.to_str().unwrap(), "--out", out.to_str().unwrap()];
        args.extend(extra);
        expect_failure(&args, "--compact 不能和");
    }
    assert!(!out.join("build.json").exists());
}

#[test]
fn incompatible_cache_modes_are_rejected() {
    let dir = scratch("cache-conflicts");
    let source = write_source(&dir, "ok", "a & b\n");
    let out = out_dir(&dir, "cache");
    for extra in [
        ["--no-cache", "--check"].as_slice(),
        ["--cache-prune-after", "--check"].as_slice(),
        ["--cache-prune-after", "--no-cache"].as_slice(),
    ] {
        let mut args = vec![
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--full",
        ];
        args.extend(extra);
        let (stdout, stderr, code) = run_raw(&args);
        assert_ne!(code, 0, "{args:?}: {stdout}");
        assert!(!stderr.trim().is_empty(), "{args:?}: clap 应给错误");
    }
}

#[test]
fn cache_byte_budget_is_scoped_to_prune() {
    let dir = scratch("max-bytes-scope");
    let out = out_dir(&dir, "scope");
    for action in ["stats", "gc", "top"] {
        expect_failure(
            &[
                "--cache",
                action,
                "--cache-max-bytes",
                "1",
                "--out",
                out.to_str().unwrap(),
            ],
            "--cache-max-bytes 只用于 --cache prune",
        );
    }
    let (report, stderr, code) = run_json(&[
        "--cache",
        "prune",
        "--cache-max-bytes",
        "0",
        "--out",
        out.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert_eq!(report["kept_manifests"], 0, "{report}");
}

#[test]
fn malformed_sources_are_rejected() {
    let dir = scratch("bad-sources");
    let out = out_dir(&dir, "bad");

    let empty = dir.join("empty.tri");
    fs::write(&empty, "# only comments\n\n").unwrap();
    expect_failure(
        &[empty.to_str().unwrap(), "--out", out.to_str().unwrap()],
        "文件里没有表达式",
    );

    let multiline = write_source(&dir, "multiline", "a & b\nc | d\n");
    expect_failure(
        &[multiline.to_str().unwrap(), "--out", out.to_str().unwrap()],
        "只能有一条表达式",
    );

    expect_failure(
        &[
            dir.join("does-not-exist.tri").to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
        ],
        "读 ",
    );
}

#[test]
fn missing_source_and_manifest_reports_usage_error() {
    let (_, stderr, code) = run_raw(&["--out", "unused"]);
    assert_ne!(code, 0);
    assert!(
        stderr.contains("需要 <source.tri> 或 --manifest"),
        "{stderr}"
    );
}

#[test]
fn verilog_input_rejects_expression_only_derived_outputs() {
    let dir = scratch("verilog-derived");
    let design = dir.join("d.v");
    fs::write(
        &design,
        "module m(input a, input b, output y);\n  assign y = a & b;\nendmodule\n",
    )
    .unwrap();
    let out = out_dir(&dir, "verilog");
    for flag in ["--emit-verilog", "--verify-hdl"] {
        expect_failure(
            &[
                design.to_str().unwrap(),
                "--out",
                out.to_str().unwrap(),
                "--full",
                flag,
            ],
            "目前只支持 .tri",
        );
    }
}

#[test]
fn decode_rejects_missing_and_corrupt_blobs() {
    let dir = scratch("decode-errors");
    let out = out_dir(&dir, "decode");
    expect_failure(
        &[
            "--decode",
            dir.join("missing.tritbin").to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
        ],
        "读 ",
    );
    let corrupt = dir.join("corrupt.tritbin");
    fs::write(&corrupt, b"not a trb2 blob").unwrap();
    expect_failure(
        &[
            "--decode",
            corrupt.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
        ],
        "TRB2",
    );
    assert!(!out.join("build.json").exists());
}

#[test]
fn cache_keep_and_threads_parse_errors_are_nonzero() {
    let dir = scratch("parse-errors");
    let source = write_source(&dir, "ok", "a & b\n");
    let out = out_dir(&dir, "parse");
    for extra in [
        ["--threads", "not-a-number"].as_slice(),
        ["--cache", "prune", "--cache-keep", "-1"].as_slice(),
        ["--cache", "top", "--cache-top", "-3"].as_slice(),
        ["--cache", "prune", "--cache-max-bytes", "-5"].as_slice(),
    ] {
        let mut args = vec![source.to_str().unwrap(), "--out", out.to_str().unwrap()];
        args.extend(extra);
        let (stdout, stderr, code) = run_raw(&args);
        assert_ne!(code, 0, "{args:?}: {stdout}");
        assert!(!stderr.trim().is_empty(), "{args:?}: clap 应给错误");
    }
}

#[test]
fn valid_cli_matrix_builds_and_keeps_json_contract() {
    let dir = scratch("cli-matrix");
    let source = write_source(&dir, "ok", "(a & b) | !c\n");
    for (name, extra) in [
        ("default", vec![]),
        ("full", vec!["--full"]),
        ("direct", vec!["--backend", "direct", "--threads", "3"]),
        ("both", vec!["--backend", "both", "--jobs", "2"]),
        ("gpu", vec!["--emit-gpu"]),
        ("verilog", vec!["--emit-verilog"]),
    ] {
        let out = out_dir(&dir, name);
        let mut args = vec![source.to_str().unwrap(), "--out", out.to_str().unwrap()];
        args.extend(extra);
        let (manifest, stderr, code) = run_json(&args);
        assert_eq!(code, 0, "{name}: {stderr}");
        assert_eq!(manifest["tool"], "trit-build", "{name}: {manifest}");
        assert_eq!(manifest["cached"], false, "{name}: {manifest}");
        assert!(manifest["source"]["hash"].as_str().is_some(), "{name}");
        assert!(manifest["outputs"].as_object().is_some(), "{name}");
        assert!(out.join("build.json").is_file(), "{name}");
        assert!(out.join("truth.tritbin").is_file(), "{name}");
    }
}
