//! 写工具公共前置：oracle 解析与 require 门禁先于装载大工件。

use super::super::{Mcp, flag};
use crate::oracle::Oracle;
use serde_json::Value;

pub(super) fn oracle(mc: &Mcp, args: &Value) -> Result<Option<Oracle>, String> {
    let oracle = mc.optional_oracle(args)?;
    if oracle.is_none() && (flag(args, "require_before") || flag(args, "require_after")) {
        return Err("require_before/require_after 需要 oracle".into());
    }
    Ok(oracle)
}
