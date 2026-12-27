//! `--check` 的输出与分派：单份一行（JSON 一份对象）、失败出口、按 `backend` 重算。
use super::check::{check_gf2, check_gf3};
use super::check_batch::{Refusal, inspect};
use super::report::Note;
use super::{modn, normalize, schema, witness, zcheck};
use crate::output::Format;
use anyhow::{Context, Result, bail};
use serde_json::{Value, json};
use std::path::Path;

/// 单份入口：输出与批量之前逐字一致，失败退出 1。
pub(crate) fn cmd(path: &Path, format: Format) -> Result<()> {
    match inspect(path) {
        Ok((_, note)) => print_single(&note, format),
        Err(refusal) => refuse(format, &refusal),
    }
}

/// 单份输出：文本一行；JSON 一份对象，形状与批量之前完全一致。
pub(crate) fn print_single((line, body): &Note, format: Format) -> Result<()> {
    if format == Format::Json {
        println!("{}", serde_json::to_string_pretty(body)?);
    } else {
        println!("复核通过：{line}");
    }
    Ok(())
}

/// 失败出口：文本模式照旧只写 stderr；JSON 模式给脚本一个可解析的对象，退出码仍是 1。
pub(crate) fn refuse(format: Format, refusal: &Refusal) -> Result<()> {
    if format == Format::Json {
        let body = json!({
            "checked": false,
            "error": refusal.message,
            "reason": refusal.reason,
        });
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        eprintln!("复核失败：{}", refusal.message);
    }
    std::process::exit(1)
}

/// 按证书自己写的 `backend` 分派：这里不猜、不降级，认不出来就退。
pub(crate) fn evaluate(value: &Value) -> Result<Note> {
    let backend = value["backend"].as_str().context("证书缺少 backend")?;
    let lhs_src = value["statement"]["lhs"]
        .as_str()
        .context("证书缺少 statement.lhs")?;
    let rhs_src = value["statement"]["rhs"]
        .as_str()
        .context("证书缺少 statement.rhs")?;
    let verdict = value["verdict"].as_str().context("证书缺少 verdict")?;
    if value["certificate"].is_null() {
        bail!(
            "这份文件不是证书：结论 {verdict}、原因 {}；本次没有产出证书，无从复核",
            value["reason"]["kind"].as_str().unwrap_or("未写")
        );
    }
    schema::verify(value)?;
    if backend == "normalize" {
        return normalize::check_normalize(value, lhs_src, rhs_src, verdict);
    }
    match backend {
        "gf3" => check_gf3(value, lhs_src, rhs_src, verdict),
        "gf2" => check_gf2(value, lhs_src, rhs_src, verdict),
        "z" => zcheck::check_z(value, lhs_src, rhs_src, verdict),
        "modn" => modn::check_modn(value, lhs_src, rhs_src, verdict),
        "witness" => witness::check_witness(value, lhs_src, rhs_src, verdict),
        other => bail!("未知后端 {other:?}，可选 gf3 / gf2 / z / modn / witness / normalize"),
    }
}
