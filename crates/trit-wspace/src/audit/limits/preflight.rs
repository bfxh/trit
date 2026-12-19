//! 日志验证集检查：先按 JSON 声明预检条数，再构造 Oracle。

use crate::audit::MAX_LOGGED_ORACLE;
use crate::error::{Error, Result};
use crate::oracle::{MAX_BOOLEAN_VARS, MAX_TERNARY_VARS};
use crate::wire;
use serde_json::Value;

fn too_large(count: usize) -> Error {
    Error::Audit(format!("验证集 {count} 条超过日志上限 {MAX_LOGGED_ORACLE}"))
}

/// 从 JSON 声明估算样本数；结构不完整时返回 `None`，交给 `oracle_from_value` 报原错。
fn declared_samples(value: &Value) -> Option<usize> {
    if value.get("inputs").is_some() || value.get("outputs").is_some() {
        let inputs = value.get("inputs").and_then(Value::as_array).map(Vec::len);
        let outputs = value.get("outputs").and_then(Value::as_array).map(Vec::len);
        return match (inputs, outputs) {
            (Some(a), Some(b)) => Some(a.max(b)),
            (Some(a), None) | (None, Some(a)) => Some(a),
            (None, None) => None,
        };
    }
    let domain = value.get("domain").and_then(Value::as_str)?;
    let vars = usize::try_from(value.get("vars")?.as_u64()?).ok()?;
    value.get("table").and_then(Value::as_str)?;
    let base = match domain {
        "boolean" if (1..=MAX_BOOLEAN_VARS).contains(&vars) => 2usize,
        "ternary" if (1..=MAX_TERNARY_VARS).contains(&vars) => 3usize,
        _ => return None,
    };
    base.checked_pow(vars as u32)
}

/// 解析验证集并拒绝超过日志单条上限的输入；上限在构造 Oracle 前先预检。
pub(crate) fn check_logged_oracle(value: &Value) -> Result<()> {
    if let Some(count) = declared_samples(value)
        && count > MAX_LOGGED_ORACLE
    {
        return Err(too_large(count));
    }
    let oracle = wire::oracle_from_value(value)?;
    if oracle.len() > MAX_LOGGED_ORACLE {
        return Err(too_large(oracle.len()));
    }
    Ok(())
}
