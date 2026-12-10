//! `prove --check` 的单份复核：读证书、按 `backend` 分派重算。

use std::path::Path;

use anyhow::{Context, Result, bail};
use serde_json::Value;

use super::check::{check_gf2, check_gf3};
use super::check_batch::{inspect, print_single, refuse};
use super::report::Note;
use super::{modn, schema, witness, zcheck};
use crate::output::Format;

pub(crate) fn cmd_check(path: &Path, format: Format) -> Result<()> {
    match inspect(path) {
        Ok((_, note)) => print_single(&note, format),
        Err(refusal) => refuse(format, &refusal),
    }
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

    match backend {
        "gf3" => check_gf3(value, lhs_src, rhs_src, verdict),
        "gf2" => check_gf2(value, lhs_src, rhs_src, verdict),
        "z" => zcheck::check_z(value, lhs_src, rhs_src, verdict),
        "modn" => modn::check_modn(value, lhs_src, rhs_src, verdict),
        "witness" => witness::check_witness(value, lhs_src, rhs_src, verdict),
        other => bail!("未知后端 {other:?}，可选 gf3 / gf2 / z / modn / witness"),
    }
}
