//! 工具面共用的高层操作：CLI 与 MCP 走同一条判决路径，避免两边分叉。
//!
//! 这里只组合已有原语，不引入新的语义：补丁仍是事务式的，修补仍只返回精确解。

mod apply;

use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;
use crate::repair::{Repair, RepairOptions, repair};

pub(crate) use apply::apply_patch_ref;
pub use apply::{PatchOutcome, apply_patch};

/// 求精确补丁并应用；找不到返回 `None`（不返回“差不多对”的网络）。
pub fn repair_net(
    net: &Net,
    oracle: &Oracle,
    options: &RepairOptions,
) -> Result<Option<(Repair, Net)>> {
    match repair(net, oracle, options)? {
        Some(found) => {
            let mut work = net.clone();
            found.patch.apply(&mut work)?;
            Ok(Some((found, work)))
        }
        None => Ok(None),
    }
}
