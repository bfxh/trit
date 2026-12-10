//! `prove --check` 的入口：读证书、按 `backend` 分派；`-f json` 时失败也出结构化对象。

use std::path::Path;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};

use super::check::{check_gf2, check_gf3};
use super::{modn, schema, witness, zcheck};
use crate::output::Format;

pub(crate) fn cmd_check(path: &Path, format: Format) -> Result<()> {
    let text = match std::fs::read_to_string(path) {
        Ok(text) => text,
        Err(error) => {
            return fail(
                format,
                "io",
                &format!("无法读取证书 {}: {error}", path.display()),
            );
        }
    };
    let value: Value = match serde_json::from_str(&text) {
        Ok(value) => value,
        Err(error) => {
            return fail(
                format,
                "invalid-json",
                &format!("证书 {} 不是合法 JSON: {error}", path.display()),
            );
        }
    };
    let reason = match value["certificate"].is_null() {
        true => "not-a-certificate",
        false => "check-failed",
    };
    match verify(&value, format) {
        Ok(()) => Ok(()),
        Err(error) => fail(format, reason, &format!("{error:#}")),
    }
}

/// 失败出口：文本模式照旧只写 stderr；JSON 模式给脚本一个可解析的对象，退出码仍是 1。
fn fail(format: Format, reason: &str, message: &str) -> Result<()> {
    if format == Format::Json {
        let body = json!({"checked": false, "error": message, "reason": reason});
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        eprintln!("复核失败：{message}");
    }
    std::process::exit(1)
}

fn verify(value: &Value, format: Format) -> Result<()> {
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

    match backend {
        "gf3" => check_gf3(value, lhs_src, rhs_src, verdict, format),
        "gf2" => check_gf2(value, lhs_src, rhs_src, verdict, format),
        "z" => zcheck::check_z(value, lhs_src, rhs_src, verdict, format),
        "modn" => modn::check_modn(value, lhs_src, rhs_src, verdict, format),
        "witness" => witness::check_witness(value, lhs_src, rhs_src, verdict, format),
        other => bail!("未知后端 {other:?}，可选 gf3 / gf2 / z / modn / witness"),
    }
}
