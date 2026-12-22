//! 流式跨片重放的类型状态实现（从 `shard.rs` 拆出，控制单文件行数）。
use crate::audit::{ReplayReport, ReplayState};
use crate::error::Result;
use crate::net::Net;

use super::{Checkpoint, ShardCursor, ValidatedShardCursor, clone_values};

/// 流式跨片重放：读一片、校验一片、应用一片，不保留分片文本。
///
/// 内部游标使用 [`ValidatedShardCursor`]：构造与恢复时一次性验证，合法路径的每次
/// `push` 不再重复扫描整张 oracle 表，也不再重复核对累计计数。
pub struct ShardReplay {
    cursor: ValidatedShardCursor,
    state: ReplayState,
}

impl ShardReplay {
    /// 从初始工件开始（创世状态天然合法）。
    #[must_use]
    pub fn new(initial: &Net) -> Self {
        Self {
            cursor: ValidatedShardCursor::genesis(),
            state: ReplayState::new(initial),
        }
    }

    /// 读入并应用下一个分片。
    pub fn push(&mut self, text: &str) -> Result<()> {
        let mut next = self.cursor.clone();
        let shard = next.push(text)?;
        let mut state = self.state.clone();
        for entry in shard.entries() {
            state.apply_entry(entry)?;
        }
        self.cursor = next;
        self.state = state;
        Ok(())
    }

    /// 已读分片数。
    #[must_use]
    pub fn shard_count(&self) -> usize {
        self.cursor.shard_count()
    }

    /// 已应用记录数。
    #[must_use]
    pub fn entries(&self) -> usize {
        self.cursor.entries()
    }

    /// 当前链头。
    #[must_use]
    pub fn head(&self) -> u64 {
        self.cursor.head()
    }

    /// 当前工件。
    #[must_use]
    pub fn net(&self) -> &Net {
        self.state.net()
    }

    /// 在当前位置取检查点（工件克隆一份）。
    #[must_use]
    pub fn checkpoint(&self) -> Checkpoint {
        let (applied, rolled_back, skipped, behavior_checked) = self.state.counters();
        Checkpoint {
            shard: self.cursor.shard_count(),
            entries: self.cursor.entries(),
            head: self.cursor.head(),
            net: self.state.net().clone(),
            applied,
            rolled_back,
            skipped,
            behavior_checked,
            oracles: clone_values(self.cursor.table()),
        }
    }

    /// 校验检查点状态自洽后继续（后续分片仍逐片验链）。
    pub fn resume(checkpoint: &Checkpoint) -> Result<Self> {
        super::replay_resume::replay(checkpoint)
    }

    /// 严格恢复：检查点非法时立即返回错误，而不是延迟到首次 `push`。
    pub fn try_resume(checkpoint: &Checkpoint) -> Result<Self> {
        let (cursor, state, checked) = Self::restore(checkpoint);
        checked?;
        Ok(Self {
            cursor: ValidatedShardCursor::from_checked(cursor),
            state,
        })
    }

    fn restore(checkpoint: &Checkpoint) -> (ShardCursor, ReplayState, Result<()>) {
        let cursor = ShardCursor::resume(
            checkpoint.shard,
            checkpoint.entries,
            checkpoint.head,
            checkpoint.oracles.clone(),
        );
        let state = ReplayState::resume(
            &checkpoint.net,
            checkpoint.entries,
            checkpoint.applied,
            checkpoint.rolled_back,
            checkpoint.skipped,
            checkpoint.behavior_checked,
        );
        let checked = ValidatedShardCursor::check(&cursor, state.counters());
        (cursor, state, checked)
    }

    /// 结束并给出重放报告与最终工件。
    #[must_use]
    pub fn finish(self) -> (ReplayReport, Net) {
        self.state.finish()
    }
}
