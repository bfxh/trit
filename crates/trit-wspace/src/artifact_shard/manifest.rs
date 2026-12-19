//! 权重分片清单的 JSON 读写与整数 / 行数校验。
use serde_json::{Value, json};

use super::{WeightManifest, WeightShard};
use crate::error::{Error, Result};
impl WeightManifest {
    /// 转成 JSON（CLI 写 `manifest.json`）。
    #[must_use]
    pub fn to_json(&self) -> Value {
        json!({
            "rows": self.rows,
            "cols": self.cols,
            "shard_rows": self.shard_rows,
            "shards": self.shards.iter().map(|shard| json!({
                "file": shard.file,
                "start": shard.start,
                "rows": shard.rows,
            })).collect::<Vec<_>>(),
        })
    }
    /// 从 JSON 解析；形状不对时返回 [`Error::Wire`]。
    pub fn from_json(value: &Value) -> Result<Self> {
        let rows = usize_of(value, "rows")?;
        let cols = usize_of(value, "cols")?;
        let shard_rows = usize_of(value, "shard_rows")?;
        if shard_rows == 0 {
            return Err(Error::Wire("manifest 的 shard_rows 必须大于 0".into()));
        }
        let entries = value
            .get("shards")
            .and_then(Value::as_array)
            .ok_or_else(|| Error::Wire("manifest 缺 shards 数组".into()))?;
        let mut shards = Vec::with_capacity(entries.len().min(1024));
        for entry in entries {
            let file = entry
                .get("file")
                .and_then(Value::as_str)
                .ok_or_else(|| Error::Wire("manifest 分片缺 file".into()))?
                .to_string();
            let start = usize_of(entry, "start")?;
            let rows = usize_of(entry, "rows")?;
            if rows == 0 || rows > shard_rows {
                return Err(Error::Wire(format!(
                    "manifest 分片 {file} 的 rows={rows} 不在 1..={shard_rows}"
                )));
            }
            shards.push(WeightShard { file, start, rows });
        }
        Ok(Self {
            rows,
            cols,
            shard_rows,
            shards,
        })
    }
}

fn usize_of(value: &Value, key: &str) -> Result<usize> {
    let number = value
        .get(key)
        .and_then(Value::as_u64)
        .ok_or_else(|| Error::Wire(format!("manifest 缺整数 {key}")))?;
    usize::try_from(number).map_err(|_| Error::Wire(format!("manifest 整数 {key} 超出 usize")))
}
