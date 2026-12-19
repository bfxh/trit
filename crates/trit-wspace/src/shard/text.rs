//! 分片文本序列化：写 header、局部 oracle 表与带 `oracle_index` 的记录行。
use serde_json::{Value, json};
use std::collections::HashMap;
use std::sync::Arc;

use super::oracles::{clone_values, index_map, oracles_digest, value_key};
use super::{SHARD_KIND, SHARD_VERSION, Shard, ShardedLog};
use crate::audit::{canonical, hex};

pub(super) fn shard_text(log: &ShardedLog, index: usize, shard: &Shard) -> String {
    let header = &shard.header;
    let local: Vec<Arc<Value>> = match header.oracle_parent {
        Some(parent_index) => {
            let parent = &log.shards[parent_index].header.oracles;
            if header.oracles.starts_with(parent) {
                header.oracles[parent.len()..].to_vec()
            } else {
                header.oracles.clone()
            }
        }
        None => header.oracles.clone(),
    };
    let digest = oracles_digest(&local);
    let parent_value = header
        .oracle_parent
        .map_or(Value::Null, |parent_index| json!(parent_index));
    let mut out = json!({
        "v": SHARD_VERSION,
        "kind": SHARD_KIND,
        "shard": index,
        "first_seq": header.first_seq,
        "count": header.count,
        "prev": hex(header.prev),
        "head": hex(header.head),
        "oracle_parent": parent_value,
        "oracles": clone_values(&local),
        "oracles_digest": hex(digest),
    })
    .to_string();
    out.push('\n');
    let mut positions: Option<HashMap<String, usize>> = None;
    for entry in &shard.entries {
        let mut value = canonical(entry, true);
        if let Some(oracle) = &entry.oracle {
            let map = positions.get_or_insert_with(|| index_map(&header.oracles));
            let index = map
                .get(&value_key(oracle.as_ref()))
                .copied()
                .expect("oracle table built from entries");
            let map = value.as_object_mut().expect("entry is an object");
            map.remove("oracle");
            map.insert("oracle_index".to_string(), json!(index));
        }
        out.push_str(&value.to_string());
        out.push('\n');
    }
    out
}
