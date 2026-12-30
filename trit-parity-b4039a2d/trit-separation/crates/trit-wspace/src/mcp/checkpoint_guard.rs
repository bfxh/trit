//! 检查点与分片前缀的一致性校验（防止越过分片数或伪造续放位置）。

use crate::shard::{Checkpoint, verify_checkpoint};

pub(super) fn verify(texts: &[String], checkpoint: &Checkpoint) -> Result<(), String> {
    verify_checkpoint(texts, checkpoint)
}
