//! 分片游标的类型状态：`ShardCursor` 是原始/恢复态，`ValidatedShardCursor` 是已一次性
//! 通过或然表与计数检查的合法态。合法态的 `push` 不再每次扫描整张 oracle 表。
use super::{Shard, ShardCursor, resume};
use crate::error::Result;
use serde_json::Value;
use std::sync::Arc;
/// 已通过 `resume::check_cursor`（或带计数的 `resume::check`）的游标。
///
/// 由 [`ShardCursor::validate`] 或 [`super::ShardReplay::try_resume`] 产生；后续每片
/// `push` 只在校验分片本身时推进，不再对继承 oracle 表做 O(表大小) 复查。
#[derive(Clone, Debug)]
pub struct ValidatedShardCursor {
    cursor: ShardCursor,
}
impl ValidatedShardCursor {
    /// 创世游标（空表、序号 0、链头创世），天然满足不变量。
    pub(super) fn genesis() -> Self {
        Self {
            cursor: ShardCursor::new(),
        }
    }
    /// 从原始游标做一次性校验并迁移到合法态。
    pub fn validate(cursor: ShardCursor) -> Result<Self> {
        resume::check_cursor(cursor.shards, cursor.seq, cursor.prev, &cursor.table)?;
        Ok(Self { cursor })
    }

    /// 校验游标与重放计数（不消费游标，供 `ShardReplay::try_resume` 一次性校验恢复态）。
    pub(super) fn check(
        cursor: &ShardCursor,
        counters: (usize, usize, usize, usize),
    ) -> Result<()> {
        resume::check(
            cursor.shards,
            cursor.seq,
            cursor.prev,
            &cursor.table,
            counters,
        )
    }

    /// 由已通过 [`Self::check`] / [`Self::validate`] 的游标直接构造。
    pub(super) fn from_checked(cursor: ShardCursor) -> Self {
        Self { cursor }
    }

    /// 读入下一个分片（必须是下一序号），校验并返回。
    pub fn push(&mut self, text: &str) -> Result<Shard> {
        self.cursor.push_checked(text)
    }

    /// 已读分片数。
    #[must_use]
    pub fn shard_count(&self) -> usize {
        self.cursor.shard_count()
    }

    /// 已读记录数。
    #[must_use]
    pub fn entries(&self) -> usize {
        self.cursor.entries()
    }

    /// 当前链头。
    #[must_use]
    pub fn head(&self) -> u64 {
        self.cursor.head()
    }

    /// 当前有效 oracle 表。
    #[must_use]
    pub fn table(&self) -> &[Arc<Value>] {
        &self.cursor.table
    }
}

impl ShardCursor {
    /// 读入下一个分片（必须是下一序号），校验并返回；调用方可以随即丢弃。
    ///
    /// 未校验游标的入口；每次都重查继承 oracle 表。高频繁放循环可先 [`Self::validate`]。
    pub fn push(&mut self, text: &str) -> Result<Shard> {
        resume::check_cursor(self.shards, self.seq, self.prev, &self.table)?;
        self.push_checked(text)
    }

    /// 类型状态迁移：校验一次游标不变量，得到后续 `push` 不再做 O(oracle 表) 复查的
    /// [`ValidatedShardCursor`]。
    pub fn validate(self) -> Result<ValidatedShardCursor> {
        ValidatedShardCursor::validate(self)
    }

    /// 便于链式调用的校验入口：`ShardCursor::resume(..).validated()?`。
    pub fn validated(self) -> Result<ValidatedShardCursor> {
        ValidatedShardCursor::validate(self)
    }
}
