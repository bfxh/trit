//! 新测试文件共享的临时目录 / CLI / JSON 工具。
//!
//! 老测试各自带一份 helper，这里只服务新增的矩阵、缓存生命周期和 CLI 契约测试。

#![allow(dead_code)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime};

pub fn bin() -> PathBuf {
    PathBuf::from(env!("CARGO_BIN_EXE_trit-build"))
}

pub fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-build-new-{}-{}-{}",
        name,
        std::process::id(),
        SystemTime::now()
            .duration_since(SystemTime::UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0)
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("创建临时目录");
    dir
}

pub fn run_raw(args: &[&str]) -> (String, String, i32) {
    let output = Command::new(bin())
        .args(args)
        .output()
        .expect("运行 trit-build");
    (
        String::from_utf8_lossy(&output.stdout).into_owned(),
        String::from_utf8_lossy(&output.stderr).into_owned(),
        output.status.code().unwrap_or(-1),
    )
}

pub fn run_json(args: &[&str]) -> (serde_json::Value, String, i32) {
    let (stdout, stderr, code) = run_raw(args);
    let value = serde_json::from_str(stdout.trim()).unwrap_or(serde_json::Value::Null);
    (value, stderr, code)
}

pub fn write_source(dir: &Path, name: &str, body: &str) -> PathBuf {
    let path = dir.join(format!("{name}.tri"));
    fs::write(&path, body).expect("写源文件");
    path
}

pub fn out_dir(dir: &Path, name: &str) -> PathBuf {
    dir.join(format!("{name}-out"))
}

pub fn build_json(out: &Path) -> serde_json::Value {
    let text = fs::read_to_string(out.join("build.json")).expect("读 build.json");
    serde_json::from_str(&text).expect("build.json 应是合法 JSON")
}

pub fn manifests(out: &Path) -> Vec<PathBuf> {
    let cache = out.join(".trit-cache");
    if !cache.is_dir() {
        return Vec::new();
    }
    fs::read_dir(cache)
        .expect("读缓存目录")
        .filter_map(|entry| entry.ok())
        .map(|entry| entry.path())
        .filter(|path| path.extension().and_then(|ext| ext.to_str()) == Some("json"))
        .collect()
}

pub fn only_manifest(out: &Path) -> PathBuf {
    let mut items = manifests(out);
    assert_eq!(items.len(), 1, "应只有一份 manifest");
    items.pop().unwrap()
}

pub fn set_mtime(path: &Path, seconds: u64) {
    let file = fs::File::options()
        .write(true)
        .open(path)
        .expect("打开待改 mtime 文件");
    file.set_times(
        fs::FileTimes::new().set_modified(SystemTime::UNIX_EPOCH + Duration::from_secs(seconds)),
    )
    .expect("设置 mtime");
}

pub fn output_hash(manifest: &serde_json::Value, name: &str) -> String {
    manifest["outputs"][name]["hash"]
        .as_str()
        .unwrap_or_else(|| panic!("manifest 缺少 {name}.hash"))
        .to_string()
}

pub fn blob_path(out: &Path, hash: &str) -> Option<PathBuf> {
    let root = out.join(".trit-cache").join("blobs");
    for name in [format!("{hash}.gz"), hash.to_string()] {
        let path = root.join(name);
        if path.is_file() {
            return Some(path);
        }
    }
    None
}

pub fn write_blob(out: &Path, hash: &str, bytes: &[u8]) -> PathBuf {
    let root = out.join(".trit-cache").join("blobs");
    fs::create_dir_all(&root).expect("创建 blob 目录");
    let path = root.join(hash);
    fs::write(&path, bytes).expect("写测试 blob");
    path
}
