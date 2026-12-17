//! 检查点与分片前缀的一致性校验（防止越过分片数或伪造续放位置）。

use crate::shard::{Checkpoint, ShardCursor};

pub(super) fn verify(texts: &[String], checkpoint: &Checkpoint) -> Result<(), String> {
    if checkpoint.shard > texts.len() {
        return Err(format!(
            "检查点 shard={} 超过分片数 {}",
            checkpoint.shard,
            texts.len()
        ));
    }
    let mut prefix = ShardCursor::new();
    for text in &texts[..checkpoint.shard] {
        prefix.push(text).map_err(|error| error.to_string())?;
    }
    if prefix.shard_count() != checkpoint.shard
        || prefix.entries() != checkpoint.entries
        || prefix.head() != checkpoint.head
    {
        return Err(format!(
            "检查点与分片前缀不一致（shard={} entries={} head={:016x}）",
            checkpoint.shard, checkpoint.entries, checkpoint.head
        ));
    }
    Ok(())
}