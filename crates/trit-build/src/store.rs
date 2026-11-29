//! 内容寻址的构建产物存储。
//!
//! 目标不是“多一个缓存目录”，而是把构建产物变成可去重、可压缩、可回收的 blob：
//! - 相同内容只写一次：`<out>/.trit-cache/blobs/<hash>[.gz]`
//! - 文本产物 gzip 冷存；压缩不划算时存 raw
//! - 输出目录仍物化一份，构建流程/测试不用改
//! - manifest 记录 `hash / bytes / stored / encoding`，GC 只删没有 manifest 引用的 blob

use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::SystemTime;

use anyhow::{Context, Result, bail};
use flate2::GzBuilder;
use flate2::read::GzDecoder;
use serde_json::{Value, json};

static TEMP_SEQ: AtomicU64 = AtomicU64::new(0);

pub(crate) struct ArtifactStore {
    root: Option<PathBuf>,
}

impl ArtifactStore {
    pub(crate) fn for_out(out_dir: &Path) -> Self {
        Self {
            root: Some(out_dir.join(".trit-cache").join("blobs")),
        }
    }

    /// 一次性构建：只把产物写到 `out/`，不落 blob、不写 manifest。
    pub(crate) fn disabled() -> Self {
        Self { root: None }
    }

    fn blob_root(&self) -> Option<&Path> {
        self.root.as_deref()
    }

    /// 写入内容寻址 blob；已存在则直接复用。返回 16 位内容哈希。
    pub(crate) fn put(&self, bytes: &[u8]) -> Result<String> {
        let hash = crate::hex(crate::hash64(bytes));
        let Some(root) = self.blob_root() else {
            return Ok(hash);
        };
        if self.blob_path(&hash).is_some() {
            return Ok(hash);
        }
        fs::create_dir_all(root)
            .with_context(|| format!("创建 blob 目录 {} 失败", root.display()))?;

        // gzip 只在小到值得时用；小文件 raw 更省一次解压。
        let gz = gzip(bytes)?;
        let (payload, ext) = if gz.len() + 16 < bytes.len() {
            (gz, ".gz")
        } else {
            (bytes.to_vec(), "")
        };
        let target = root.join(format!("{hash}{ext}"));
        if !target.exists() {
            write_atomic(&target, &payload)?;
        }
        Ok(hash)
    }

    /// 写入 blob，同时把原始字节物化到输出路径；避免为刚生成的产物再解压一次。
    pub(crate) fn put_and_write(&self, bytes: &[u8], dest: &Path) -> Result<String> {
        let hash = self.put(bytes)?;
        write_atomic(dest, bytes)?;
        Ok(hash)
    }

    /// 从 blob 还原到输出路径；blob 不存在或解压失败都返回错误。
    pub(crate) fn materialize(&self, hash: &str, dest: &Path) -> Result<()> {
        let bytes = self.read(hash)?;
        write_atomic(dest, &bytes)
    }

    pub(crate) fn stored_len(&self, hash: &str) -> Result<u64> {
        let path = self
            .blob_path(hash)
            .with_context(|| format!("blob {hash} 不存在"))?;
        Ok(fs::metadata(&path)
            .with_context(|| format!("读 blob 元数据 {} 失败", path.display()))?
            .len())
    }

    fn read(&self, hash: &str) -> Result<Vec<u8>> {
        let path = self
            .blob_path(hash)
            .with_context(|| format!("blob {hash} 不存在"))?;
        let raw = fs::read(&path).with_context(|| format!("读 blob {} 失败", path.display()))?;
        if path.extension().and_then(|ext| ext.to_str()) == Some("gz") {
            let mut decoder = GzDecoder::new(&raw[..]);
            let mut out = Vec::new();
            decoder
                .read_to_end(&mut out)
                .with_context(|| format!("解压 blob {} 失败", path.display()))?;
            Ok(out)
        } else {
            Ok(raw)
        }
    }

    fn blob_path(&self, hash: &str) -> Option<PathBuf> {
        let root = self.blob_root()?;
        let gz = root.join(format!("{hash}.gz"));
        if gz.is_file() {
            return Some(gz);
        }
        let raw = root.join(hash);
        raw.is_file().then_some(raw)
    }
}

/// 缓存统计：逻辑字节、唯一字节、实际存储字节、去重/压缩节省、未引用 blob。
pub(crate) fn stats(out_dir: &Path) -> Result<Value> {
    let cache_dir = out_dir.join(".trit-cache");
    let store = ArtifactStore::for_out(out_dir);
    let mut manifests = 0u64;
    let mut manifest_files = 0u64;
    let mut manifest_bytes = 0u64;
    let mut logical_bytes = 0u64;
    let mut unique_bytes = 0u64;
    let mut referenced: std::collections::BTreeMap<String, u64> = std::collections::BTreeMap::new();

    if cache_dir.is_dir() {
        for entry in fs::read_dir(&cache_dir)
            .with_context(|| format!("读缓存目录 {} 失败", cache_dir.display()))?
        {
            let entry = entry?;
            let path = entry.path();
            if path.extension().and_then(|ext| ext.to_str()) != Some("json") {
                continue;
            }
            manifest_files += 1;
            manifest_bytes = manifest_bytes.saturating_add(entry.metadata()?.len());
            let Ok(text) = fs::read_to_string(&path) else {
                continue;
            };
            let Ok(manifest) = serde_json::from_str::<Value>(&text) else {
                continue;
            };
            let Some(outputs) = manifest.get("outputs").and_then(Value::as_object) else {
                continue;
            };
            manifests += 1;
            for info in outputs.values() {
                let Some(hash) = info.get("hash").and_then(Value::as_str) else {
                    continue;
                };
                let bytes = info.get("bytes").and_then(Value::as_u64).unwrap_or(0);
                logical_bytes = logical_bytes.saturating_add(bytes);
                referenced.entry(hash.to_string()).or_insert(bytes);
            }
        }
    }

    for bytes in referenced.values() {
        unique_bytes = unique_bytes.saturating_add(*bytes);
    }
    let blobs = match store.blob_root() {
        Some(root) => blob_files(root)?,
        None => Vec::new(),
    };
    let stored_bytes = blobs.iter().map(|blob| blob.bytes).sum::<u64>();
    let blob_count = blobs.len();
    let unreferenced = blobs
        .iter()
        .filter(|blob| !referenced.contains_key(&blob.hash))
        .count();
    let dedup_saved = logical_bytes.saturating_sub(unique_bytes);
    let compression_saved = unique_bytes.saturating_sub(stored_bytes);
    Ok(json!({
        "cache_dir": cache_dir.display().to_string(),
        "manifest_files": manifest_files,
        "manifest_bytes": manifest_bytes,
        "manifests": manifests,
        "blobs": blob_count,
        "logical_bytes": logical_bytes,
        "unique_bytes": unique_bytes,
        "stored_bytes": stored_bytes,
        "dedup_saved_bytes": dedup_saved,
        "compression_saved_bytes": compression_saved,
        "saved_bytes": logical_bytes.saturating_sub(stored_bytes),
        "unreferenced_blobs": unreferenced,
    }))
}

/// 删除没有任何 manifest 引用的 blob；返回删除/保留统计。
pub(crate) fn gc(out_dir: &Path) -> Result<Value> {
    let cache_dir = out_dir.join(".trit-cache");
    let store = ArtifactStore::for_out(out_dir);
    let mut referenced = std::collections::BTreeSet::new();

    if cache_dir.is_dir() {
        for entry in fs::read_dir(&cache_dir)
            .with_context(|| format!("读缓存目录 {} 失败", cache_dir.display()))?
        {
            let entry = entry?;
            let path = entry.path();
            if path.extension().and_then(|ext| ext.to_str()) != Some("json") {
                continue;
            }
            let Ok(text) = fs::read_to_string(&path) else {
                continue;
            };
            let Ok(manifest) = serde_json::from_str::<Value>(&text) else {
                continue;
            };
            if let Some(outputs) = manifest.get("outputs").and_then(Value::as_object) {
                for info in outputs.values() {
                    if let Some(hash) = info.get("hash").and_then(Value::as_str) {
                        referenced.insert(hash.to_string());
                    }
                }
            }
        }
    }

    let mut removed_files = 0u64;
    let mut removed_bytes = 0u64;
    let mut kept_files = 0u64;
    let mut kept_bytes = 0u64;
    let Some(root) = store.blob_root() else {
        return Ok(json!({
            "cache_dir": cache_dir.display().to_string(),
            "removed_files": 0,
            "removed_bytes": 0,
            "kept_files": 0,
            "kept_bytes": 0,
        }));
    };
    for blob in blob_files(root)? {
        if referenced.contains(&blob.hash) {
            kept_files += 1;
            kept_bytes = kept_bytes.saturating_add(blob.bytes);
            continue;
        }
        fs::remove_file(&blob.path)
            .with_context(|| format!("删除 blob {} 失败", blob.path.display()))?;
        removed_files += 1;
        removed_bytes = removed_bytes.saturating_add(blob.bytes);
    }
    Ok(json!({
        "cache_dir": cache_dir.display().to_string(),
        "removed_files": removed_files,
        "removed_bytes": removed_bytes,
        "kept_files": kept_files,
        "kept_bytes": kept_bytes,
    }))
}

/// 只保留最近 `keep` 份 manifest；若给了 `max_bytes`，再按“最新优先”把
/// 保留 manifest 引用的唯一 blob 存储字节压到预算内。删完 manifest 后统一 gc。
/// `build.json` 不在 `.trit-cache` 下，不受影响。
pub(crate) fn prune(out_dir: &Path, keep: usize, max_bytes: Option<u64>) -> Result<Value> {
    let cache_dir = out_dir.join(".trit-cache");
    let store = ArtifactStore::for_out(out_dir);
    let mut manifests: Vec<(PathBuf, SystemTime, u64)> = Vec::new();
    if cache_dir.is_dir() {
        for entry in fs::read_dir(&cache_dir)
            .with_context(|| format!("读缓存目录 {} 失败", cache_dir.display()))?
        {
            let entry = entry?;
            let path = entry.path();
            if path.extension().and_then(|ext| ext.to_str()) != Some("json") {
                continue;
            }
            let meta = entry.metadata()?;
            manifests.push((
                path,
                meta.modified().unwrap_or(SystemTime::UNIX_EPOCH),
                meta.len(),
            ));
        }
    }

    // 新→旧；mtime 相同用路径做稳定裁决。
    manifests.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    let keep = keep.max(1);
    let blob_sizes = match store.blob_root() {
        Some(root) => blob_files(root)?
            .into_iter()
            .map(|blob| (blob.hash, blob.bytes))
            .collect::<std::collections::BTreeMap<_, _>>(),
        None => std::collections::BTreeMap::new(),
    };
    let mut kept_hashes = std::collections::BTreeSet::new();
    let mut kept_stored_bytes = 0u64;
    let mut limited_by = "manifest_count";
    let mut keep_count = manifests.len();
    if let Some(limit) = max_bytes {
        limited_by = "not_reached";
        keep_count = 0;
        for (index, (path, _, _)) in manifests.iter().enumerate() {
            if keep_count >= keep {
                keep_count = index;
                limited_by = "manifest_count";
                break;
            }
            let hashes = manifest_hashes(path);
            let mut extra = 0u64;
            let mut new_hashes = Vec::new();
            for hash in hashes {
                if !kept_hashes.contains(&hash) {
                    extra = extra.saturating_add(blob_sizes.get(&hash).copied().unwrap_or(0));
                    new_hashes.push(hash);
                }
            }
            // 第一份清单即使超预算也保留，否则缓存会变成空目录。
            if keep_count > 0 && kept_stored_bytes.saturating_add(extra) > limit {
                keep_count = index;
                limited_by = "max_bytes";
                break;
            }
            kept_hashes.extend(new_hashes);
            kept_stored_bytes = kept_stored_bytes.saturating_add(extra);
            keep_count = index + 1;
        }
        if keep_count == manifests.len() {
            limited_by = "not_reached";
        }
    } else {
        keep_count = keep_count.min(keep);
    }
    if max_bytes.is_none() {
        for (path, _, _) in manifests.iter().take(keep_count) {
            for hash in manifest_hashes(path) {
                if !kept_hashes.contains(&hash) {
                    kept_hashes.insert(hash.clone());
                    kept_stored_bytes = kept_stored_bytes
                        .saturating_add(blob_sizes.get(&hash).copied().unwrap_or(0));
                }
            }
        }
    }

    let kept_manifests = keep_count as u64;
    let removed_manifests = manifests.len().saturating_sub(keep_count) as u64;
    let mut removed_manifest_bytes = 0u64;
    for (path, _, len) in manifests.into_iter().skip(keep_count) {
        fs::remove_file(&path)
            .with_context(|| format!("删除旧 manifest {} 失败", path.display()))?;
        removed_manifest_bytes = removed_manifest_bytes.saturating_add(len);
    }

    let gc_stats = gc(out_dir)?;
    Ok(json!({
        "cache_dir": cache_dir.display().to_string(),
        "kept_manifests": kept_manifests,
        "removed_manifests": removed_manifests,
        "removed_manifest_bytes": removed_manifest_bytes,
        "kept_stored_bytes": kept_stored_bytes,
        "max_bytes": max_bytes,
        "limited_by": limited_by,
        "gc": gc_stats,
    }))
}

/// 一份 manifest 引用的全部 blob hash；读不到或结构不对时按空集合处理。
fn manifest_hashes(path: &Path) -> std::collections::BTreeSet<String> {
    let Ok(text) = fs::read_to_string(path) else {
        return std::collections::BTreeSet::new();
    };
    let Ok(manifest) = serde_json::from_str::<Value>(&text) else {
        return std::collections::BTreeSet::new();
    };
    let mut hashes = std::collections::BTreeSet::new();
    if let Some(outputs) = manifest.get("outputs").and_then(Value::as_object) {
        for info in outputs.values() {
            if let Some(hash) = info.get("hash").and_then(Value::as_str) {
                hashes.insert(hash.to_string());
            }
        }
    }
    hashes
}

/// 按 `stored` 字节从大到小列出 blob，附引用它的 manifest 数量。
pub(crate) fn top(out_dir: &Path, limit: usize) -> Result<Value> {
    let cache_dir = out_dir.join(".trit-cache");
    let store = ArtifactStore::for_out(out_dir);
    let mut references: std::collections::BTreeMap<String, usize> =
        std::collections::BTreeMap::new();

    if cache_dir.is_dir() {
        for entry in fs::read_dir(&cache_dir)
            .with_context(|| format!("读缓存目录 {} 失败", cache_dir.display()))?
        {
            let entry = entry?;
            let path = entry.path();
            if path.extension().and_then(|ext| ext.to_str()) != Some("json") {
                continue;
            }
            let Ok(text) = fs::read_to_string(&path) else {
                continue;
            };
            let Ok(manifest) = serde_json::from_str::<Value>(&text) else {
                continue;
            };
            if let Some(outputs) = manifest.get("outputs").and_then(Value::as_object) {
                for info in outputs.values() {
                    if let Some(hash) = info.get("hash").and_then(Value::as_str) {
                        *references.entry(hash.to_string()).or_insert(0) += 1;
                    }
                }
            }
        }
    }

    let blobs = match store.blob_root() {
        Some(root) => blob_files(root)?,
        None => Vec::new(),
    };
    let total_blobs = blobs.len();
    let mut rows: Vec<(String, u64, &'static str, usize)> = blobs
        .into_iter()
        .map(|blob| {
            let refs = references.get(&blob.hash).copied().unwrap_or(0);
            (blob.hash, blob.bytes, blob.encoding, refs)
        })
        .collect();
    rows.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    rows.truncate(limit.max(1));
    let items = rows
        .into_iter()
        .map(|(hash, stored, encoding, refs)| {
            json!({
                "hash": hash,
                "stored": stored,
                "encoding": encoding,
                "referenced_by_manifests": refs,
            })
        })
        .collect::<Vec<_>>();
    Ok(json!({
        "cache_dir": cache_dir.display().to_string(),
        "blobs": total_blobs,
        "top_limit": limit.max(1),
        "top": items,
    }))
}

/// `blobs/` 下的一个文件；哈希去掉 `.gz`，并记录实际编码。
struct BlobFile {
    hash: String,
    bytes: u64,
    encoding: &'static str,
    path: PathBuf,
}

/// 返回 blob 文件清单；同时识别 `.gz` 与 raw。
fn blob_files(root: &Path) -> Result<Vec<BlobFile>> {
    let mut out = Vec::new();
    if !root.is_dir() {
        return Ok(out);
    }
    for entry in
        fs::read_dir(root).with_context(|| format!("读 blob 目录 {} 失败", root.display()))?
    {
        let entry = entry?;
        let path = entry.path();
        if !path.is_file() {
            continue;
        }
        let Some(name) = path.file_name().and_then(|name| name.to_str()) else {
            continue;
        };
        let (hash, encoding) = match name.strip_suffix(".gz") {
            Some(hash) => (hash, "gzip"),
            None => (name, "raw"),
        };
        if hash.len() != 16 || !hash.bytes().all(|byte| byte.is_ascii_hexdigit()) {
            continue;
        }
        let bytes = entry.metadata()?.len();
        out.push(BlobFile {
            hash: hash.to_ascii_lowercase(),
            bytes,
            encoding,
            path,
        });
    }
    Ok(out)
}

fn gzip(bytes: &[u8]) -> Result<Vec<u8>> {
    // mtime=0：同样的内容在不同机器/时间压出同样的 gzip 字节，便于跨机去重。
    let mut encoder = GzBuilder::new()
        .mtime(0)
        .write(Vec::new(), flate2::Compression::default());
    encoder.write_all(bytes).context("gzip 压缩失败")?;
    encoder.finish().context("gzip 收尾失败")
}

/// 同目录临时文件 + rename；Windows 上目标存在时先删再 rename。
pub(crate) fn write_atomic(path: &Path, bytes: &[u8]) -> Result<()> {
    let parent = path.parent().context("路径没有父目录")?;
    fs::create_dir_all(parent).with_context(|| format!("创建目录 {} 失败", parent.display()))?;
    let name = path
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("artifact");
    let seq = TEMP_SEQ.fetch_add(1, Ordering::Relaxed);
    let tmp = parent.join(format!(".{name}.{}.{}.tmp", std::process::id(), seq));
    fs::write(&tmp, bytes).with_context(|| format!("写临时文件 {} 失败", tmp.display()))?;
    if path.exists() {
        // Windows rename 不能覆盖；先移走目标，失败再清理临时文件。
        if let Err(error) = fs::remove_file(path) {
            let _ = fs::remove_file(&tmp);
            bail!("替换 {} 失败：{error}", path.display());
        }
    }
    fs::rename(&tmp, path).with_context(|| {
        let _ = fs::remove_file(&tmp);
        format!("写入 {} 失败", path.display())
    })
}
