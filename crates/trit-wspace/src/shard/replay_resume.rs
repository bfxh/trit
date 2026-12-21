//! 从公开 `Checkpoint` 恢复 `ShardReplay`：先过状态自洽校验，再构造重放器。

use super::{Checkpoint, ShardCursor, ShardReplay};
use crate::audit::ReplayState;
use crate::error::Result;

pub(super) fn replay(checkpoint: &Checkpoint) -> Result<ShardReplay> {
    super::resume::check(
        checkpoint.shard,
        checkpoint.entries,
        checkpoint.head,
        &checkpoint.oracles,
        (
            checkpoint.applied,
            checkpoint.rolled_back,
            checkpoint.skipped,
            checkpoint.behavior_checked,
        ),
    )?;
    Ok(ShardReplay {
        cursor: ShardCursor::resume(
            checkpoint.shard,
            checkpoint.entries,
            checkpoint.head,
            checkpoint.oracles.clone(),
        ),
        state: ReplayState::resume(
            &checkpoint.net,
            checkpoint.entries,
            checkpoint.applied,
            checkpoint.rolled_back,
            checkpoint.skipped,
            checkpoint.behavior_checked,
        ),
    })
}
