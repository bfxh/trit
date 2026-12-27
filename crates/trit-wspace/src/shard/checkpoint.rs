//! 检查点与分片前缀的完整绑定校验：链头、工件、计数器与 oracle 表必须一致。

use super::{Checkpoint, ShardedLog};
use crate::audit::GENESIS;
use crate::codec::checksum;

/// 校验检查点与前缀分片在链头、工件校验和、oracle 表与计数器上完全一致。
#[rustfmt::skip] pub fn verify_checkpoint(texts: &[String], checkpoint: &Checkpoint) -> Result<(), String> {
    if checkpoint.shard > texts.len() {
        return Err(format!(
            "检查点 shard={} 超过分片数 {}",
            checkpoint.shard,
            texts.len()
        ));
    }
    let log =
        ShardedLog::from_texts(&texts[..checkpoint.shard]).map_err(|error| error.to_string())?;
    log.verify_chain().map_err(|error| error.to_string())?;
    if checkpoint.entries != log.len() || checkpoint.head != log.head() {
        return Err(format!(
            "检查点与分片前缀不一致（shard={} entries={} head={:016x}）",
            checkpoint.shard, checkpoint.entries, checkpoint.head
        ));
    }
    if checkpoint.shard == 0 {
        if checkpoint.applied != 0
            || checkpoint.rolled_back != 0
            || checkpoint.skipped != 0
            || checkpoint.behavior_checked != 0
            || !checkpoint.oracles.is_empty()
        {
            return Err("检查点 shard=0 却带有非零计数或 oracle 表".into());
        }
        if checkpoint.head != GENESIS {
            return Err("检查点 shard=0 的链头不是创世值".into());
        }
        return Ok(());
    }
    let last = log
        .shards()
        .get(checkpoint.shard - 1)
        .ok_or_else(|| "检查点缺少对应分片".to_string())?;
    let entry = last
        .entries()
        .last()
        .ok_or_else(|| "检查点前缀的最后分片为空".to_string())?;
    let net_sum = checksum(&checkpoint.net);
    if net_sum != entry.after {
        return Err(format!(
            "检查点工件校验和 {net_sum:016x} 与前缀最后一条 after {:016x} 不一致",
            entry.after
        ));
    }
    if !super::oracles::same_values(&checkpoint.oracles, &last.header().oracles) {
        return Err("检查点 oracle 表与前缀有效表不一致".into());
    }
    let (mut applied, mut rolled_back, mut skipped, mut behavior) = (0usize, 0usize, 0usize, 0usize);
    for shard in log.shards() {
        for entry in shard.entries() {
            if !entry.applied {
                skipped += 1;
            } else if entry.rolled_back {
                rolled_back += 1;
            } else {
                applied += 1;
            }
            if entry.oracle.is_some() {
                behavior += 1;
            }
        }
    }
    if (applied, rolled_back, skipped, behavior)
        != (
            checkpoint.applied,
            checkpoint.rolled_back,
            checkpoint.skipped,
            checkpoint.behavior_checked,
        )
    {
        return Err(format!(
            "检查点计数与前缀记录不一致（applied={} rolled_back={} skipped={} behavior_checked={}）",
            checkpoint.applied, checkpoint.rolled_back, checkpoint.skipped, checkpoint.behavior_checked
        ));
    }
    Ok(())
}
