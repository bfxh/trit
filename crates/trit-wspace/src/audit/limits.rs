//! 审计日志 / 分片解析时的验证集大小护栏（与记录侧 `MAX_LOGGED_ORACLE` 同口径）。

use crate::audit::MAX_LOGGED_ORACLE;
use crate::error::{Error, Result};
use crate::wire;
use serde_json::Value;

/// 解析验证集并拒绝超过日志单条上限的输入。
pub(crate) fn check_logged_oracle(value: &Value) -> Result<()> {
    let oracle = wire::oracle_from_value(value)?;
    if oracle.len() > MAX_LOGGED_ORACLE {
        return Err(Error::Audit(format!(
            "验证集 {} 条超过日志上限 {MAX_LOGGED_ORACLE}",
            oracle.len()
        )));
    }
    Ok(())
}
