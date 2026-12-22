//! 从公开 `Checkpoint` 恢复 `ShardReplay`：委托类型状态恢复路径完成一次性校验。

use super::{Checkpoint, ShardReplay};
use crate::error::Result;

pub(super) fn replay(checkpoint: &Checkpoint) -> Result<ShardReplay> {
    ShardReplay::try_resume(checkpoint)
}
