//! 检查点状态自洽：shard=0 只能是空起点，shard>0 的每个分片至少贡献一条记录。

use serde_json::Value;

use crate::error::Result;
use crate::wire::wire;

pub(super) fn check(shard: usize, entries: usize, head: u64, oracles: &[Value]) -> Result<()> {
    if shard == 0 {
        if entries != 0 || head != crate::audit::GENESIS || !oracles.is_empty() {
            return Err(wire(
                "checkpoint shard=0 必须 entries=0、head 为创世值且 oracles 为空",
            ));
        }
        return Ok(());
    }
    if entries < shard {
        return Err(wire(format!(
            "checkpoint shard={shard} 超过 entries={entries}（每个分片至少一条记录）"
        )));
    }
    Ok(())
}
