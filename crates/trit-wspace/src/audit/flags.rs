//! 审计条目的 `applied` / `rolled_back` 组合校验：回滚条目必须已经应用过。

use serde_json::Value;

use crate::error::{Error, Result};

pub(super) fn check(applied: bool, rolled_back: bool) -> Result<()> {
    if rolled_back && !applied {
        return Err(Error::Audit(
            "回滚条目必须 applied=true（不能 applied=false 且 rolled_back=true）".into(),
        ));
    }
    Ok(())
}

pub(super) fn parse(value: &Value) -> Result<(bool, bool)> {
    let applied = value
        .get("applied")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    let rolled_back = value
        .get("rolled_back")
        .and_then(Value::as_bool)
        .unwrap_or(false);
    check(applied, rolled_back)?;
    Ok((applied, rolled_back))
}
