//! 产物差分矩阵：变量数 × 后端 × 冷/热/损坏缓存。
//!
//! 3/6 变量进默认门禁；12 变量矩阵写盘量约 500 MB，单独 `--ignored` 运行。
//! 同一源在 table/direct/both 三个后端下，`truth.csv` 与 `truth.tritbin` 必须逐字节相同；
//! 后端的差别只应出现在 `lookup.c` / `direct.c` 这类派生面。

mod common;

use std::fs;
use std::path::Path;

use common::{blob_path, out_dir, output_hash, run_json, scratch, write_source};

const BACKENDS: [&str; 3] = ["table", "direct", "both"];

fn source(vars: usize) -> String {
    match vars {
        3 => "(a & b) | !c".to_string(),
        6 => "((a & b) | (c & d)) ^ !(e | f)".to_string(),
        12 => "(v0 & v1) | (v2 & v3) | (v4 & v5) | (v6 & v7) | (v8 & v9) | (v10 & v11)".to_string(),
        other => panic!("未定义 {other} 变量的矩阵源"),
    }
}

fn expected_outputs(backend: &str) -> &'static [&'static str] {
    match backend {
        "table" => &["expr.txt", "truth.tritbin", "truth.csv", "lookup.c"],
        "direct" => &["expr.txt", "truth.tritbin", "truth.csv", "direct.c"],
        "both" => &[
            "expr.txt",
            "truth.tritbin",
            "truth.csv",
            "lookup.c",
            "direct.c",
        ],
        other => panic!("未知后端 {other}"),
    }
}

fn build(source: &Path, out: &Path, backend: &str) -> serde_json::Value {
    let (manifest, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
        "--backend",
        backend,
        "--threads",
        "1",
    ]);
    assert_eq!(
        code,
        0,
        "{} / {backend}: {stderr}\n{manifest}",
        source.display()
    );
    manifest
}

fn assert_output_set(out: &Path, backend: &str) {
    for name in expected_outputs(backend) {
        let path = out.join(name);
        assert!(path.is_file(), "{backend} 缺少 {name}");
        assert!(
            fs::metadata(&path).map(|meta| meta.len()).unwrap_or(0) > 0,
            "{backend} 的 {name} 是空文件"
        );
    }
}

fn assert_same_hashes(left: &serde_json::Value, right: &serde_json::Value, names: &[&str]) {
    for name in names {
        assert_eq!(
            output_hash(left, name),
            output_hash(right, name),
            "{name} 的哈希在缓存前后变了"
        );
    }
}

fn corrupt_output_then_check(source: &Path, out: &Path, backend: &str) {
    fs::write(out.join("truth.csv"), b"corrupt output\n").unwrap();
    let (check, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
        "--backend",
        backend,
        "--threads",
        "1",
        "--check",
    ]);
    assert_ne!(code, 0, "{backend}: 被改写的 truth.csv 必须让 --check 失败");
    assert_eq!(check["ok"], false, "{backend}: {check}\n{stderr}");
    assert!(
        check["bad"].as_array().is_some_and(|bad| !bad.is_empty()),
        "{backend}: {check}"
    );
}

fn corrupt_blob_then_rebuild(
    source: &Path,
    out: &Path,
    backend: &str,
    manifest: &serde_json::Value,
) {
    let hash = output_hash(manifest, "truth.csv");
    let blob = blob_path(out, &hash).unwrap_or_else(|| panic!("{backend}: truth.csv blob 不存在"));
    fs::write(&blob, b"corrupt blob").unwrap();
    fs::remove_file(out.join("truth.csv")).unwrap();
    let rebuilt = build(source, out, backend);
    assert_eq!(
        rebuilt["cached"], false,
        "{backend}: 缺输出 + 坏 blob 必须重建"
    );
    assert_eq!(
        output_hash(&rebuilt, "truth.csv"),
        hash,
        "{backend}: 重建后的 truth.csv 必须回到原哈希"
    );
    assert_output_set(out, backend);
}

fn run_case(vars: usize) {
    let dir = scratch(&format!("matrix-{vars}"));
    let source_path = write_source(&dir, &format!("matrix-{vars}"), &source(vars));
    let mut canonical: Option<(String, String)> = None;

    for backend in BACKENDS {
        let out = out_dir(&dir, &format!("{vars}-{backend}"));
        let cold = build(&source_path, &out, backend);
        assert_eq!(cold["cached"], false, "{vars}/{backend}: 冷构建");
        assert_output_set(&out, backend);

        let csv_hash = output_hash(&cold, "truth.csv");
        let bin_hash = output_hash(&cold, "truth.tritbin");
        if let Some((first_csv, first_bin)) = &canonical {
            assert_eq!(
                &csv_hash, first_csv,
                "{vars}: {backend} 的 truth.csv 与其它后端不一致"
            );
            assert_eq!(
                &bin_hash, first_bin,
                "{vars}: {backend} 的 truth.tritbin 与其它后端不一致"
            );
        } else {
            canonical = Some((csv_hash.clone(), bin_hash));
        }

        let hot = build(&source_path, &out, backend);
        assert_eq!(hot["cached"], true, "{vars}/{backend}: 热缓存");
        assert_same_hashes(&cold, &hot, expected_outputs(backend));

        corrupt_output_then_check(&source_path, &out, backend);
        let repaired = build(&source_path, &out, backend);
        assert_eq!(
            repaired["cached"], false,
            "{vars}/{backend}: 输出损坏后必须重建"
        );
        assert_output_set(&out, backend);
        assert_eq!(
            output_hash(&repaired, "truth.csv"),
            csv_hash,
            "{vars}/{backend}: 修复后的 CSV 必须回到原哈希"
        );

        corrupt_blob_then_rebuild(&source_path, &out, backend, &repaired);
        let repaired_hot = build(&source_path, &out, backend);
        assert_eq!(
            repaired_hot["cached"], true,
            "{vars}/{backend}: 坏 blob 重建后必须可以再次命中"
        );
        let (check, stderr, code) = run_json(&[
            source_path.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--full",
            "--backend",
            backend,
            "--threads",
            "1",
            "--check",
        ]);
        assert_eq!(code, 0, "{vars}/{backend}: 修复后 --check 失败: {stderr}");
        assert_eq!(check["ok"], true, "{vars}/{backend}: {check}");
    }

    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn matrix_3_and_6_vars_all_backends_and_cache_states() {
    for vars in [3, 6] {
        run_case(vars);
    }
}
#[path = "artifact_matrix/heavy.rs"]
mod heavy;
