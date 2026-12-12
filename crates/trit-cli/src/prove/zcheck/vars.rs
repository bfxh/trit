//! 整数证书的变量表与强度：`field.vars` 与 `certificate.vars` 都只是写证书的人的说法。
//!
//! 两张展开表的键只是指数向量，第几个槽对应哪个变量全靠变量表——表被逐项复核了、变量表
//! 却没复核，读证书的人照样会把项读到别的变量上去（把 `y` 改名成 `w`，`--check` 也认）。
//! 所以按 `judge` 同一套办法重算变量表（两侧交叉相乘后出现过的变量、按名字排序），要求
//! 两处记录都与它逐字一致；顺手把 `strength` 收成 `integer`——Z 上没有模数可弱化，写
//! `modn`／`none` 不是「更保守」，是没有意义的说法。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{IntExpr, variables};

/// 复核器认的变量表：两侧交叉相乘后出现过的变量，按名字排序。
pub(super) fn computed(lhs: &IntExpr, rhs: &IntExpr) -> Vec<String> {
    let mut all = variables(lhs);
    for var in variables(rhs) {
        if !all.contains(&var) {
            all.push(var);
        }
    }
    all.sort();
    all.into_iter().map(|var| var.name().to_string()).collect()
}

/// 两处变量表都必须与重算一致；`strength` 必须是 `integer`。
pub(super) fn check(value: &Value, lhs: &IntExpr, rhs: &IntExpr) -> Result<()> {
    let expected = computed(lhs, rhs);
    same("certificate.vars", &value["certificate"]["vars"], &expected)?;
    same("field.vars", &value["field"]["vars"], &expected)?;
    match value["strength"].as_str() {
        Some("integer") => Ok(()),
        other => bail!("证书的 strength 应为 integer（Z 上没有模数可弱化），收到 {other:?}"),
    }
}

fn same(name: &str, recorded: &Value, expected: &[String]) -> Result<()> {
    let items = recorded
        .as_array()
        .with_context(|| format!("证书缺 {name}"))?;
    let names: Option<Vec<String>> = items
        .iter()
        .map(|item| item.as_str().map(str::to_string))
        .collect();
    let names = names.with_context(|| format!("{name} 应为字符串数组"))?;
    if names.as_slice() != expected {
        bail!("证书里的 {name} 与重算的变量表不一致：证书 {names:?} / 重算 {expected:?}");
    }
    Ok(())
}
