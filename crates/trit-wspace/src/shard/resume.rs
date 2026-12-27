//! 检查点直接构造后的自洽校验：与 JSON 入口和 `verify_checkpoint` 保持同一组状态不变量。

use std::{borrow::Borrow, sync::Arc};

use serde_json::Value;

use super::MAX_SHARD_ORACLES;
use crate::audit::GENESIS;
use crate::error::{Error, Result};

pub(super) fn check<T: Borrow<Value>>(
    shard: usize,
    entries: usize,
    head: u64,
    oracles: &[T],
    counters: (usize, usize, usize, usize),
) -> Result<()> {
    check_oracles(oracles)?;
    let (applied, rolled_back, skipped, behavior_checked) = counters;
    let total = applied
        .checked_add(rolled_back)
        .and_then(|value| value.checked_add(skipped));
    let counters_zero = applied == 0 && rolled_back == 0 && skipped == 0 && behavior_checked == 0;
    if shard == 0 {
        if entries != 0 || head != GENESIS || !oracles.is_empty() || !counters_zero {
            return Err(Error::Audit(
                "检查点 shard=0 必须 entries=0、head 为创世值、无计数且 oracles 为空".into(),
            ));
        }
        return Ok(());
    }
    if entries < shard {
        return Err(Error::Audit(format!(
            "检查点 shard={shard} 超过 entries={entries}（每个分片至少一条记录）"
        )));
    }
    if total != Some(entries) || behavior_checked > entries {
        return Err(Error::Audit(format!(
            "检查点计数与 entries={entries} 不一致或溢出（applied={applied} rolled_back={rolled_back} skipped={skipped} behavior_checked={behavior_checked}）"
        )));
    }
    Ok(())
}
#[rustfmt::skip] fn check_oracles<T: Borrow<Value>>(oracles: &[T]) -> Result<()> { if oracles.len() > MAX_SHARD_ORACLES { return Err(Error::Audit(format!("oracle 表 {} 项超过上限 {MAX_SHARD_ORACLES}", oracles.len()))); } for oracle in oracles { crate::audit::limits::check_logged_oracle(oracle.borrow())?; } Ok(()) }
#[rustfmt::skip] pub(super) fn check_cursor(shard: usize, entries: usize, head: u64, oracles: &[Arc<Value>]) -> Result<()> { check_oracles(oracles)?; if shard == 0 { if entries != 0 || head != GENESIS || !oracles.is_empty() { return Err(Error::Audit("游标 shard=0 必须 entries=0、head 为创世值且 oracles 为空".into())); } } else if entries < shard { return Err(Error::Audit(format!("游标 shard={shard} 超过 entries={entries}（每个分片至少一条记录）"))); } Ok(()) }
