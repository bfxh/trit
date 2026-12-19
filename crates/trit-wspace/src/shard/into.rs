//! 审计日志按条切分（从 `shard.rs` 拆出，控制单文件行数）。

use std::collections::HashSet;
use std::sync::Arc;

use serde_json::Value;

use crate::audit::{AuditLog, GENESIS};
use crate::error::{Error, Result};

use super::oracles::oracle_table;
use super::{
    MAX_SHARD_ORACLES, MAX_TOTAL_ORACLE_REFS, Shard, ShardHeader, ShardedLog, oracles_digest,
    value_key,
};
impl AuditLog {
    /// 按条数切分（先验证整条链；空日志得到 0 个分片）。
    pub fn into_shards(self, max_entries: usize) -> Result<ShardedLog> {
        if max_entries == 0 {
            return Err(Error::Audit("分片大小必须大于 0".into()));
        }
        self.verify_chain()?;
        let entries = self.entries().to_vec();
        let mut shards: Vec<Shard> = Vec::new();
        let mut offset = 0usize;
        let mut prev = GENESIS;
        let mut inherited: Vec<Arc<Value>> = Vec::new();
        let mut inherited_keys: HashSet<String> = HashSet::new();
        let mut total_refs = 0usize;
        while offset < entries.len() {
            let end = (offset + max_entries).min(entries.len());
            let chunk = &entries[offset..end];
            let local: Vec<Arc<Value>> = oracle_table(chunk)
                .into_iter()
                .filter(|oracle| !inherited_keys.contains(&value_key(oracle.as_ref())))
                .collect();
            if inherited.len().saturating_add(local.len()) > MAX_SHARD_ORACLES {
                return Err(Error::Audit(format!(
                    "分片 {} 的 oracle 表超过上限 {MAX_SHARD_ORACLES}",
                    shards.len()
                )));
            }
            let digest = oracles_digest(&local);
            let mut oracles = inherited.clone();
            for oracle in &local {
                inherited_keys.insert(value_key(oracle.as_ref()));
                oracles.push(oracle.clone());
            }
            total_refs = total_refs
                .checked_add(oracles.len())
                .filter(|total| *total <= MAX_TOTAL_ORACLE_REFS)
                .ok_or_else(|| Error::Audit("分片 oracle 表累计引用超过上限".into()))?;
            let head = chunk.last().map_or(prev, |entry| entry.chain);
            let parent = if shards.is_empty() {
                None
            } else {
                Some(shards.len() - 1)
            };
            shards.push(Shard {
                header: ShardHeader {
                    shard: shards.len(),
                    first_seq: offset,
                    count: chunk.len(),
                    prev,
                    head,
                    oracles: oracles.clone(),
                    oracle_parent: parent,
                    oracles_digest: digest,
                },
                entries: chunk.to_vec(),
            });
            inherited = oracles;
            prev = head;
            offset = end;
        }
        Ok(ShardedLog { shards })
    }
}
