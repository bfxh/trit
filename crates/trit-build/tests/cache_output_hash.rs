//! 缓存清单里的 `outputs[*].hash` 必须是 16 位 hex；恶意路径不得被 materialize（#965）。

mod common;

use std::fs;

use common::{manifests, out_dir, run_json, scratch, write_source};

#[test]
fn malicious_output_hash_does_not_copy_outside_file() {
    let dir = scratch("hash-path");
    let source = write_source(&dir, "case", "a & b\n");
    let out = out_dir(&dir, "hash");
    let (manifest, stderr, code) =
        run_json(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
    assert_eq!(manifest["cached"], false);

    let secret = dir.join("outside").join("secret.txt");
    fs::create_dir_all(secret.parent().unwrap()).unwrap();
    fs::write(&secret, b"SECRET-OUTSIDE-FILE-965\n").unwrap();

    let cache_manifest = manifests(&out).pop().expect("应有缓存清单");
    let mut cache: serde_json::Value =
        serde_json::from_str(&fs::read_to_string(&cache_manifest).unwrap()).unwrap();
    cache["outputs"]["leak.txt"] = serde_json::json!({
        "bytes": 24,
        "hash": "../../../outside/secret.txt",
        "stored": 24
    });
    fs::write(&cache_manifest, serde_json::to_vec_pretty(&cache).unwrap()).unwrap();
    assert!(!out.join("leak.txt").exists());

    let (again, stderr, code) =
        run_json(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}\n{again}");
    assert!(!out.join("leak.txt").exists(), "恶意 hash 被物化到产物目录");
    assert_eq!(
        fs::read(&secret).unwrap(),
        b"SECRET-OUTSIDE-FILE-965\n",
        "包外文件不应被改写"
    );
}
