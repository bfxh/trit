//! 复核「强度标注」：`integer_bound` 与 `strength` 都是写证书的人自己的说法。
//!
//! 只拦**过度声称**：证书里记了界，就必须与复核器重算的界逐字相等（单模按模数、多模按
//! 模数乘积判「够不够小」），`strength` 也必须随之写成 `integer`；记 `null`（或干脆不写）
//! 表示「只claim 模下相等」——那是保守方向，自动降级证书就这么落，不判红。

use anyhow::{Result, bail};
use serde_json::Value;

pub(in crate::prove) mod multi;

/// 证书里记的界：单模是数字，多模是十进制串，`null` 或缺失表示「没升级」。
pub(super) fn recorded(certificate: &Value) -> Result<Option<String>> {
    match &certificate["integer_bound"] {
        Value::Null => Ok(None),
        Value::String(text) => Ok(Some(text.clone())),
        Value::Number(number) => Ok(Some(number.to_string())),
        other => bail!("证书里的 integer_bound 既不是数也不是串：{other}"),
    }
}

/// 单模的界：`width::integer_bound` 已经保证「小于模数才给值」。
pub(super) fn single(bound: Option<u128>) -> Option<String> {
    bound.map(|value| value.to_string())
}

/// 复核一处：记录必须与重算相等，`strength` 必须随记录走。
pub(super) fn verify(
    value: &Value,
    recorded: Option<String>,
    expected: Option<String>,
) -> Result<()> {
    if let Some(bound) = &recorded
        && Some(bound.as_str()) != expected.as_deref()
    {
        bail!("证书里的 integer_bound 与重算的界不一致：证书 {bound} / 重算 {expected:?}");
    }
    let want = if recorded.is_some() {
        "integer"
    } else {
        "modn"
    };
    match value["strength"].as_str() {
        Some(strength) if strength == want => Ok(()),
        Some(strength) => {
            bail!("证书的 strength 与 integer_bound 不一致：{strength:?}／应为 {want:?}")
        }
        None => bail!("证书缺少 strength"),
    }
}
