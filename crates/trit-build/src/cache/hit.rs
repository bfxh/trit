//! 产物缓存命中：认 `build.json` 里每个产物的哈希；产物缺失时从 blob 还原。
//!
//! 从 `main.rs` 拆出，主流程只负责「算」与「写」；缓存判断独立可测。

use std::fs;
use std::path::Path;

use serde_json::Value;

use crate::hash64;
use crate::hex;
use crate::store::ArtifactStore;

/// 读缓存清单；产物哈希全部对得上就返回清单（可跳过构建）。
/// 产物不存在但 blob 有记录时先物化；产物内容被篡改仍判 miss。
pub(crate) fn cache_hit(
    manifest_path: &Path,
    out_dir: &Path,
    store: &ArtifactStore,
) -> Option<Value> {
    let text = fs::read_to_string(manifest_path).ok()?;
    let manifest: Value = serde_json::from_str(&text).ok()?;
    let outputs = manifest.get("outputs")?.as_object()?;
    for (name, info) in outputs {
        let path = crate::safe_path::safe_join(out_dir, name)?;
        let expected = info.get("hash")?.as_str()?;
        if !path.is_file() && store.materialize(expected, &path).is_err() {
            return None;
        }
        let bytes = fs::read(&path).ok()?;
        if hex(hash64(&bytes)) != expected {
            return None;
        }
    }
    Some(manifest)
}
