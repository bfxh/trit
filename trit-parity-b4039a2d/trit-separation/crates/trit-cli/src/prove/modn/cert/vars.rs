//! `field.vars` 与 `field.ring` 只是写证书的人的说法：模展开表的键是指数向量，第几个槽
//! 对应哪个变量全靠变量表——表逐项复核了、变量表没复核，读证书的人照样会把项读到别的
//! 变量上去（把 `y` 改名成 `w`，`--check` 也认）。
//!
//! 这里按 `judge` 同一套重算（两侧交叉相乘后出现过的变量、去重、按名字排序），要求
//! `field.vars` 与它逐字一致，`field.ring` 也必须由「模数 + 同一份变量表」拼出来。

use anyhow::{Context, Result, bail};
use serde_json::Value;
use trit_mdd::{IntExpr, Var, variables};

/// 两侧出现过的变量，按名字排序——与 `judge` 同一套。
pub(in crate::prove) fn computed(lhs: &IntExpr, rhs: &IntExpr) -> Vec<&'static str> {
    let mut all = variables(lhs);
    for var in variables(rhs) {
        if !all.contains(&var) {
            all.push(var);
        }
    }
    all.sort();
    all.into_iter().map(Var::name).collect()
}

/// `field.vars` 必须与 `expected` 逐字一致；`field.ring` 要么只写模数，要么把同一份变量表
/// 也拼进去——拼了就得拼对。
pub(in crate::prove) fn check(field: &Value, expected: &[&str], ring_prefix: &str) -> Result<()> {
    let items = field["vars"].as_array().context("证书缺 field.vars")?;
    let names: Option<Vec<&str>> = items.iter().map(|item| item.as_str()).collect();
    let names = names.context("field.vars 应为字符串数组")?;
    if names != expected {
        bail!("证书里的 field.vars 与重算的变量表不一致：证书 {names:?} / 重算 {expected:?}");
    }
    let ring = field["ring"].as_str().context("证书缺 field.ring")?;
    let named = format!("{ring_prefix}[{}]", expected.join(","));
    if ring != ring_prefix && ring != named {
        bail!("证书里的 field.ring 与重算的变量表不一致：证书 {ring} / 重算 {named}");
    }
    Ok(())
}

/// 多模：变量表取自逐模重算的第一份，`ring` 前缀是各模数并排写出来的乘积。
pub(in crate::prove) fn check_multi(
    field: &Value,
    judged: &[super::super::ModJudged],
    moduli: &[u64],
) -> Result<()> {
    let first = judged.first().context("多模证成至少要有一张表")?;
    let prefix = moduli
        .iter()
        .map(|modulus| format!("Z/{modulus}Z"))
        .collect::<Vec<_>>()
        .join("×");
    check(field, &first.vars, &prefix)
}
